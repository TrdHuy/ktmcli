extends SceneTree

const Model = preload("res://game/skill_tree.gd")
const Spells = preload("res://game/spells.gd")

func _initialize():
	await process_frame
	var model = Model.new()
	var mode:String = model.core_mode
	assert(mode in ["script","compare","native"])
	var skills := {}
	var learned := []
	for id in [1,2,107,106,96,98]:
		skills[str(id)] = {"Name":"Kỹ năng %d"%id,"RequireLevel":30 if id==98 else 10,
			"MaxSkillLevel":20,"Icon":"atlas","ShortDesc":"Chi tiết","RawPropertiesConfig":"none"}
		learned.append({2:id,3:0,6:2,7:id!=106})
	var faction := {"Subs":{"1":{"ID":1,"Name":"A","SkillIDs":[96,98]},
		"2":{"ID":2,"Name":"B","SkillIDs":[107,106,98]}}}
	model.load_rows(faction,2,12,4,learned,skills,1)
	assert((model.core!=null)==(mode!="script"))
	assert(model.view().rows.size()==1 and model.view().rows[0].id==1)
	model.choose(1)
	model.adjust(0,1)
	assert(not model.added and not model.order())
	model.choose(2)
	assert(model.view().rows[0].display=="Chưa học")
	for index in [0,0,0,1,2]:
		model.adjust(index,1)
		model.view()
	assert(model.remaining==1 and model.order()=={"route":2,"changes":{107:3}})
	assert(model.view().rows[0].bonus==2 and not model.view().rows[0].more)
	learned[2][4] = 850
	assert(not model.needs_refresh(learned,2,4))
	assert(model.needs_refresh(learned.duplicate(),2,4))
	for i in 3:
		model.adjust(0,-1)
	assert(model.view().rows[0].display=="0" and model.remaining==4 and not model.order())
	model.choose(1)
	model.choose(2)
	assert(model.view().rows[0].display=="Chưa học")
	model.load_rows({},2,12,1,learned,skills,1)
	assert(model.groups.size()==1 and not model.view().rows)
	model.load_rows(faction,0,30,1,null,skills,1)
	assert(model.groups.size()==3 and not model.view().rows)

	# The Unity Mono comparator can permute equal requirements. Compare
	# mode sends edits to the same skill without changing the visible order.
	var ids := []
	learned = []
	for id in range(10,27):
		ids.append(id)
		learned.append({2:id,3:1,6:0,7:true})
		skills[str(id)] = {"Name":"Tên %d"%id,"RequireLevel":5,"MaxSkillLevel":5,
			"RawPropertiesConfig":"none","FullDesc":"Nội dung %d"%id}
	faction = {"Subs":{"1":{"ID":1,"Name":"A","SkillIDs":ids}}}
	model.load_rows(faction,0,10,2,learned,skills,1)
	model.choose(1)
	var actual:Array = model.view().rows.map(func(r):return r.id)
	if mode=="native":
		assert(actual==[10,24,23,22,21,20,19,25,18,16,15,14,13,12,11,17,26])
	elif mode=="compare":
		assert(model.compare_ties>0)
	var spells = Spells.new({"skills":skills,"curves":{},"enchant":{}})
	var tip:Dictionary = model.details(1,spells,{}, {},0)
	assert(tip.main.name==skills[str(actual[1])].Name)
	for index in [1,0]:
		model.adjust(index,1)
		assert(model.order().changes.has(actual[index]))
	assert(model.view().remaining==0 and model.order().changes.keys()==[actual[1],actual[0]])
	assert(model.compare_mismatches==0)
	if "--catalog" in OS.get_cmdline_user_args():
		check_catalog()
	print("PASS skill tree ",mode," remapped=",model.compare_ties)
	quit()

# Optional local run against the same packed data and UI tests as check.gd.
func check_catalog():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var schools:Dictionary = JSON.parse_string(archive.read_file("visuals.json").get_string_from_utf8()).factions
	var data:Dictionary = JSON.parse_string(archive.read_file("spells.json").get_string_from_utf8())
	var symbols:Dictionary = JSON.parse_string(archive.read_file("symbols.json").get_string_from_utf8())
	archive.close()
	var model = Model.new()
	var branches := 0
	var skills := 0
	for school in schools.values():
		var seen := {}
		for sub in school.Subs.values():
			for id in sub.SkillIDs:
				seen[int(id)] = {2:int(id),3:1,6:2,7:true}
		var learned := seen.values()
		learned.reverse()
		model.load_rows(school,0,180,3,learned,data.skills,1)
		assert((model.core!=null)==(model.core_mode!="script"))
		for index in range(1,model.groups.size()):
			branches += 1
			model.choose(index)
			var rows:Array = model.view().rows
			for i in rows.size():
				skills += 1
				model.adjust(i,1)
				if model.added:
					assert(model.order().changes.keys()==[rows[i].id])
				model.adjust(i,-1)
				assert(not model.order())
	assert(branches>0 and skills>0 and model.compare_mismatches==0)
	preload("res://tests/skill_tree.gd").run(root,Model,preload("res://ui/skill_tree.gd"),Spells,
		preload("res://ui/item_details.gd"),data,symbols,schools["5"])
	print("PASS skill catalog ",model.core_mode," branches=",branches," skills=",skills," ties=",model.compare_ties)
