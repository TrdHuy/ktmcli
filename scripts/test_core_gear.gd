extends SceneTree

const Rating = preload("res://game/rating.gd")
const Inspect = preload("res://game/inspection.gd")
const Profile = preload("res://game/profile_gear.gd")

func _initialize():
	await process_frame
	var rating = Rating.new()
	var mode:String = rating.gear_mode
	assert(mode in ["script","compare","native"])
	if mode!="script":
		assert(ClassDB.class_exists(&"KtmRating") and ClassDB.class_exists(&"KtmInspection"))
	check_scores(rating)
	check_profiles()
	if "--catalog" in OS.get_cmdline_user_args():
		check_catalog(rating)
	assert(rating.gear_mismatches==0)
	print("PASS gear ",mode)
	quit()

func check_scores(rating):
	var item := {"Name":"Mũ","IsEquip":true,"DetailType":1.0,"Level":2.0,"ItemValue":200,
		"GreenProp":[{"MagicName":"one","MagicLevel":1,"Index":5}],
		"HiddenProp":[{"MagicName":"two","MagicLevel":2,"Index":3}]}
	var tables := {"levels":{"0":{"Value":100},"1":{"Value":200}},"modifiers":[
		{"MagicName":"one","Level":1,"ItemValue":200,"Suffix":"A"},
		{"MagicName":"two","Level":2,"ItemValue":150,"Suffix":"B"}],
		"values":{"Magic_Combine_Def":{"MagicSourceDef":[{"MagicName":"one","Index":0}],
			"MagicDescDef":[{"MagicName":"two","ListValue":[400]}]},
			"List_Equip_Random_Pos":[{"MAGIC_POS":1.0,"Value":100},{"MAGIC_POS":2.0,"Value":200}],
			"List_Equip_Type_Rate":[{"EquipType":1.0,"Value":100},{"EquipType":1.0,"Value":0}],
			"List_Equip_Level":[{"Level":2.0,"Value":100}],
			"List_StarLevelStruct":[{"StarLevel":6.0,"NameColor":"purple","EmptyStar":12}],
			"List_Equip_StarLevel":[{"EQUIP_DETAIL_TYPE":1,"EQUIP_LEVEL_2":712,"STAR_LEVEL":6.0},
				{"EQUIP_DETAIL_TYPE":16,"EQUIP_LEVEL_2":500,"STAR_LEVEL":6.0}],
			"List_Enhance_Value":[{"EnhanceTimes":1,"Value":10}]}}
	rating.setup(tables)
	assert((rating.gear_core!=null)==(rating.gear_mode!="script"))
	assert(rating.label(item,1)=="Mũ - B +1" and rating.label(item,1,false)=="Mũ - B")
	assert(rating.adjusted(item,1)==712 and not rating.calculate(item,0,{}))
	var score:Dictionary = rating.calculate(item,1,{})
	assert(score.Value==712 and score.EmptyStar==12 and rating.score_color(score)==Color("d82efa"))
	score.Value = 0
	assert(rating.calculate(item,1,{}).Value==712)
	item.DetailType = 16.0
	assert(rating.calculate(item,0,{0:"1|5",1:"2|9"}).Value==500)
	assert(not rating.calculate(item,0,{0:"1|x",1:"2|9"}))
	tables.values.List_StarLevelStruct = []
	rating.setup(tables)
	assert(not rating.calculate(item,0,{0:"1|5",1:"2|9"}))
	assert(rating.wealth_text(163840625)=="16384.0620")

func check_profiles():
	var panel = preload("res://ui/inspection.gd").new()
	root.add_child(panel)
	preload("res://tests/inspection.gd").check(panel,Inspect,preload("res://infra/network/driver/proto.gd"))
	panel.free()
	preload("res://tests/profile_gear.gd").run(root,preload("res://ui/profile.gd"),Profile,
		preload("res://infra/network/driver/bag_modify.gd"),preload("res://infra/network/driver/warehouse.gd"))
	preload("res://tests/item_details.gd").run(root,preload("res://game/item_details.gd"),
		preload("res://ui/item_details.gd"),preload("res://ui/item_stars.gd"))
	var row := {1:80,2:43,3:103,14:{3:"Name"},27:"retained"}
	var session := {"local_id":7,"name":"A","faction":3,"honor":1,"prestige":0,"wealth":10200,
		"goods":[{3:103},row],"vitals":{"level":5}}
	var state:Dictionary = Profile.snapshot(session,true)
	assert(is_same(state.gear[3],row) and state.gear[3][3]==103 and state.wealth==1)
	assert(not Inspect.build(111,{1:0},{},{},{}))
	assert(not Inspect.build(1111,{1:7},{},{},{}))

func check_catalog(rating):
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var catalog:Dictionary = JSON.parse_string(archive.read_file("items.json").get_string_from_utf8())
	rating.setup(JSON.parse_string(archive.read_file("upgrades.json").get_string_from_utf8()))
	archive.close()
	var count := 0
	for item in catalog.values():
		if not item.IsEquip:
			continue
		var forge := int(item.ItemID)%17
		var params := {0:"7|12",1:"12|0"}
		assert(rating.label(item,forge)==rating.script_label(item,forge))
		var score:Dictionary = rating.calculate(item,forge,params)
		assert(score==rating.script_calculate(item,forge,params))
		var points := int(score.get("Value",0))
		assert(rating.wealth_text(points)==rating.script_wealth_text(points))
		count += 1
	assert(count>0)
	print("PASS gear catalog ",rating.gear_mode," items=",count)
