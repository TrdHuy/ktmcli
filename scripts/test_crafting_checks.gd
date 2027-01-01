# Chế tạo, cường hóa, ghép đá và nộp đồ.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_refining,
		check_sort,
		check_forge,
		check_submission]

func pack_cases() -> Array[Callable]:
	return [check_production,
		check_crystal_flow]

func check_production():
	preload("res://tests/crafting.gd").run(root,preload("res://src/game/crafting.gd"),preload("res://src/ui/crafting.gd"),preload("res://src/infra/network/session.gd"))
	var service = preload("res://src/infra/network/driver.gd").new()
	service.active = true
	service.character = {56:{1:{2:1,3:0}}}
	var craft = preload("res://src/game/crafting.gd").new()
	var menu = preload("res://src/ui/crafting.gd").new()
	root.add_child(menu)
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	craft.data = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).trades
	archive.close()
	assert(craft.data.TotalRecipe.size()==1751)
	craft.items = {"2184":{"Name":"A"},"2194":{"Name":"B"}}
	var snapshot := {"energy":[0,4],"trades":service.character[56],"goods":[],"production":service.production}
	craft.observe(snapshot)
	check_arrangement(craft,snapshot)
	craft.choose(1,5,1)
	craft.select(1)
	var list:Dictionary = craft.choices()
	assert(list.trades.size()==5 and list.trades[0]=={"id":1,"name":craft.trade(1).Name,"level":1} and list.chosen==1)
	assert(craft.listing(craft.recipe).name=="B" and craft.listing(craft.recipe).level==1)
	list.rows = [craft.listing(craft.recipe)]
	menu.refresh(list,0)
	assert(not craft.ready)
	craft.energy[1] = 5
	craft.select(1)
	craft.automatic = true
	assert(craft.request().has("warning") and not craft.automatic)
	craft.goods = [{2:2184,9:1},{2:2184,9:2}]
	craft.count()
	assert(craft.stock[2184]==3 and craft.components().materials[0].owned==3 and craft.times(craft.recipe)==1)
	assert(craft.request()=={"op":"craft","id":1})
	service.ingest(server_frame(50058,"1"))
	craft.begin()
	craft.advance(0.5)
	assert(craft.percent==50)
	craft.advance(0.5)
	assert(craft.percent==100 and craft.pending and not craft.request())
	service.ingest(server_frame(50059,"1:2:100"))
	assert(service.production==[50058,50059])
	craft.observe(snapshot)
	assert(craft.ready and not craft.pending and craft.trade_level(1)==2)
	assert(craft.status().text.contains("100/"))
	service.ingest(server_frame(50059,"-1"))
	assert(service.production.size()==3 and craft.trade_level(1)==2)
	menu.update_status(craft.status())
	assert(menu.tally.text.begins_with("EXP 100/") and menu.rank.text.ends_with("cấp 2"))
	menu.free()
	service.free()

# Trên bảng công thức thật: nghề nào cũng mở ra là có món, không nghề nào mặc định vào loại "Nhiệm vụ", nghề không có công thức thì ẩn.
func check_arrangement(craft,snapshot:Dictionary):
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	craft.items = JSON.parse_string(archive.read_file("items.json").get_string_from_utf8())
	craft.quests = JSON.parse_string(archive.read_file("journal.json").get_string_from_utf8()).tasks
	archive.close()
	var model = preload("res://src/game/crafting.gd").new()
	model.data = craft.data
	model.items = craft.items
	model.quests = craft.quests
	craft.items = {"2184":{"Name":"A"},"2194":{"Name":"B"}}
	var trades := {}
	for group in range(1,12):
		trades[group] = {2:25,3:0}
	model.learn({"energy":[900,900],"trades":trades,"goods":[]})
	var shown := []
	for tab in [1,0]:
		model.reset(tab)
		for group in model.choices().trades.map(func(row): return row.id):
			model.arrange(group)
			shown.append(group)
			assert(model.selected and model.kind!=1 and not model.reason(),str(group))
			assert(model.level==20 and model.components().materials.size()>0)
			# Dòng nào của nghề cũng đủ tên và cấp, món nghề chưa tới thì mang khóa.
			var rows:Array = model.rows_of(group).map(model.listing).filter(func(row): return not row.is_empty())
			assert(rows.size()==model.rows_of(group).size() and rows.all(func(row): return row.locked==(row.level>25) and row.name),str(group))
	assert(shown==[1,2,3,4,5,6,7,8,9,10])
	model.reset(1)
	model.arrange()
	assert([model.category,model.kind,model.level]==[1,5,20])
	assert(model.source(2184)=="Mua tại tiệm binh khí." and model.source(2264)=="Mua tại tiệm thuốc.")
	# Kết cánh (2265) là dược liệu quý, không tiệm nào bán. Gói cũ chưa ghi nguồn rơi trong mô tả nên đặt câu của gói mới vào đây (KiemTheMobile#473).
	model.items["2265"].Intro = "Dược liệu quý, rơi từ quái Tinh Anh, Thủ Lĩnh cấp 30 đến 49.<enter><color=gold>Có thể gia công.<color>"
	assert(model.find_source(2265)=="Rơi từ quái Tinh Anh, Thủ Lĩnh cấp 30 đến 49.",model.find_source(2265))
	assert(model.source(2194)=="Gia công ở nghề Khoáng.")
	assert(model.source(2384)=="Nhận từ nhiệm vụ Tầm Sư Học Nghệ, mất thì mua lại ở tiệm Tạp Hóa." and model.source(2436)=="Chạm vào món để xem mô tả.")
	# Mười nhiệm vụ chính dạy chế tạo đều mở đúng món. Nhiệm vụ Thương hội cần món không công thức nào làm ra, nên về mặc định.
	var lessons := 0
	for row in model.quests.values():
		if int(row.TargetType)==10:
			model.wanted = [int(row.PropsName)]
			var found:bool = model.seek()
			assert(found==(int(row.TaskClass)==0),row.Title)
			if found:
				lessons += 1
				assert(model.makes(model.recipe,int(row.PropsName)) and not model.note,row.Title)
	assert(lessons==10)
	model.arrange(1,45)
	assert(not model.selected and model.locked and not model.reason())
	assert(model.status().hint=="Cần nghề %s cấp 60, hiện cấp 25."%model.trade(1).Name,model.status().hint)
	# Từ vũ khí sang công thức của nguyên liệu, rồi quay lại đúng món.
	model.reset(0)
	model.arrange(6)
	var first := int(model.recipe.ID)
	var stuff := int(model.recipe.ListStuffRequest[0].ItemTemplateID)
	assert(model.follow(stuff) and model.gene==1 and model.makes(model.recipe,stuff) and model.choices().back)
	model.back()
	assert(int(model.recipe.ID)==first and model.gene==0 and not model.choices().back)

func check_sort():
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.character = {27:[{1:7}]}
	driver.ingest(packed_frame(237,PackedByteArray([10,4,8])))
	assert(driver.character[27][0][1]==7 and not driver.take_bag())
	driver.ingest(packed_frame(237,PackedByteArray([10,4,8,42,88,2,10,4,8,45,88,1])))
	assert(driver.character[27].size()==2 and driver.character[27][0][11]==2 and driver.character[27][1][1]==45)
	assert(driver.take_bag()[0].reload)
	driver.ingest(packed_frame(237,PackedByteArray()))
	assert(driver.character[27]==[])
	driver.free()

func check_forge():
	preload("res://tests/forge_school.gd").run(root,AidTransport,preload("res://src/infra/network/proto.gd"),
		preload("res://src/infra/network/forge.gd"),preload("res://src/ui/other_face.gd"),
		preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"))
	const Forge = preload("res://src/infra/network/forge.gd")
	var order := {"item":8,"stones":[3,130],"recipe":24,"product":67,"kind":4,"currency":2}
	assert(Forge.encode(50047,order)==PackedByteArray([8,8,16,3,16,130,1,24,2]))
	assert(Forge.encode(50048,order)==PackedByteArray([8,3,8,130,1,16,2]))
	assert(Forge.encode(50049,order)==PackedByteArray([8,8,16,2]))
	assert(Forge.encode(50075,order)==PackedByteArray([8,8,16,3,16,130,1,24,4]))
	assert(Forge.encode(50137,order)==PackedByteArray([8,8,16,24,24,3,24,130,1,32,67]))
	assert(Forge.encode(50138,order)=="8".to_ascii_buffer())
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	for code in [50047,50048,50049,50075]:
		driver.ingest(server_frame(code,"-1"))
		assert(not driver.forge_results)
		driver.ingest(server_frame(code,"0"))
		assert(driver.forge_results.size()==int(code==50047))
		if code==50047:
			var failed:Dictionary = driver.forge_results.pop_front()
			assert(not failed.effect and not failed.refresh and failed.clear)
		driver.ingest(server_frame(code,"1"))
		var result:Dictionary = driver.forge_results.pop_front()
		assert(result.clear and result.effect==(code in [50047,50075]) and result.remove_source==(code==50049))
	driver.ingest(server_frame(50137,"")+server_frame(50138,""))
	assert(driver.forge_results[0].close and driver.forge_results[1].clear)
	driver.free()

func check_crystal_flow():
	var mixer = preload("res://src/game/crystals.gd").new()
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var items:Dictionary = JSON.parse_string(archive.read_file("items.json").get_string_from_utf8())
	archive.close()
	mixer.load_items(items)
	preload("res://tests/crystals.gd").run(root,preload("res://src/game/crystals.gd"),preload("res://src/ui/crystals.gd"),preload("res://src/infra/network/forge.gd"),items)
	assert(mixer.stones.size()==24)
	var refine = preload("res://src/game/crystals.gd").new()
	assert(refine.configure("UIEquipRefineToFS",null,items,{}))
	var gear := {1:70,2:3619,4:0,6:"",10:1}
	assert(refine.allowed(gear) and refine.order(0,0).has("warning"))
	assert(refine.add(gear)=="" and refine.add(gear)!="")
	assert(refine.view(items).products[0].name=="Ngũ Hành Hồn Thạch" and refine.view(items).products[0].count==153)
	assert(refine.order(0,0)=={"command":50138,"item":70})
	refine.complete()
	assert(refine.slots.is_empty())
	var now := preload("res://src/game/values.gd").milliseconds("2025-01-01T00:00:00")
	gear[6] = "2025-01-01 23:59:59"
	assert(refine.refined(gear,items["3619"],now)==null)
	gear[6] = "2025-01-03 00:00:00"
	assert(refine.refined(gear,items["3619"],now)==10)
	var normal := {"DetailType":3,"MakeCost":1999,"Level":7,"IsEquip":true}
	gear[10] = 0
	assert(refine.refined(gear,normal,now)==null)
	gear[14] = {3:"Maker"}
	assert(refine.refined(gear,normal,now)==1)
	gear[4] = 1
	assert(refine.refined(gear,normal,now)==null)
	for mode in [-1,-2]:
		var split = preload("res://src/game/crystals.gd").new()
		archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))
		var prices:Dictionary = JSON.parse_string(archive.read_file("upgrades.json").get_string_from_utf8()).values
		archive.close()
		assert(split.configure("UISplitEquipCrystalStones" if mode==-1 else "UISplitCrystalStone",[10,80],items,prices))
		assert(split.order(0,0).has("warning"))
		assert(split.add({1:6,2:3737 if mode==-1 else 183,4:9,10:0})!="")
		assert(split.add({1:7,2:3737 if mode==-1 else 192,4:10,10:0})=="")
		assert(split.order(0,0)=={"command":50049,"item":7,"currency":mode})
		assert(not split.view(items).products.is_empty())
		split.complete()
		assert(split.slots.is_empty()==(mode==-2))
	assert(mixer.order(0,0).has("warning"))
	for id in 15:
		assert(mixer.add({1:id,2:183,10:0})=="")
	assert(mixer.add({1:26,2:183,10:0})!="")
	mixer.slots.erase(1)
	mixer.add({1:91,2:183,10:0})
	assert(mixer.order(10000,0).has("warning"))
	assert(mixer.order(0,150).stones[1]==91)
	mixer.bound = false
	assert(mixer.order(150,0).currency==1)
	var panel = preload("res://src/ui/crystals.gd").new()
	root.add_child(panel)
	panel.display(mixer.view(items))
	assert(panel.slots.size()==15 and panel.fee.text=="150")
	panel.slots[1].pressed.emit()
	assert(panel.events[0].actions[0].intent.id==1)
	panel.free()

func check_submission():
	preload("res://tests/custom_windows.gd").run(AidTransport,preload("res://src/infra/network/session.gd"),
		preload("res://src/infra/network/proto.gd"),preload("res://src/game/crystals.gd"),
		preload("res://tests/social_wire.gd"),preload("res://tests/forge_school.gd"))
	const Proto = preload("res://src/infra/network/proto.gd")
	const Packet = preload("res://src/infra/network/submission.gd")
	var model = preload("res://src/game/submission.gd").new()
	var panel = preload("res://src/ui/submission.gd").new()
	root.add_child(panel)
	var items := {"10":{"Name":"A","IsEquip":true},"11":{"Name":"B","IsEquip":false}}
	var stock := [{1:1,2:10,3:-1,9:1},{1:2,2:10,3:-1,9:1}]
	for i in range(3,19):
		stock.append({1:i,2:11,3:-1,9:2})
	for required in [false,true]:
		var request := Packet.open(50079,Proto.encode("g2_c_input_equip_and_materials",{1:"Test",4:required,5:"tag"}))
		model.open(request,stock,items)
		assert(model.submit().has("warning"))
		assert(model.put(1).is_empty() and not model.put(2).is_empty())
		assert(model.submit().has("warning")==required)
		model.put(3)
		model.put(4)
		var reply = Proto.decode("c2_g_input_equip_and_materials",Packet.encode(model.submit()))
		assert(reply[1][1]==1 and reply[2].size()==1 and reply[2][0][1]==4 and reply[3]=="tag")
		panel.display(model.view())
		assert(panel.placed.get_child_count()==15 and panel.equipment.entry.source[1]==1)
		model.remove(-1)
		assert(model.submit().has("warning"))
	model.open(Packet.open(50078,Proto.encode("g2_c_input_items",{1:"Test",4:"tag2"})),stock,items)
	assert(model.submit().has("warning"))
	model.put(1)
	var response = Proto.decode("c2_g_input_items",Packet.encode(model.submit()))
	assert(response[1][0][1]==1 and response[2]=="tag2")
	panel.display({})
	assert(panel.code.visible and not panel.bag.visible)
	panel.free()

func check_refining():
	preload("res://tests/equip_level_up.gd").run(root,preload("res://src/game/equip_level_up.gd"),preload("res://src/ui/equip_level_up.gd"),preload("res://src/infra/network/forge.gd"))
	preload("res://tests/enhance.gd").run(root,preload("res://src/game/enhance.gd"),preload("res://src/ui/enhance.gd"),
		preload("res://src/infra/network/forge_notice.gd"),preload("res://src/infra/network/forge.gd"))
	preload("res://tests/signet.gd").run(root,preload("res://src/game/signet.gd"),preload("res://src/ui/signet.gd"),
		preload("res://src/infra/network/goods_notice.gd"),preload("res://src/infra/network/forge.gd"),preload("res://src/infra/network/proto.gd"))
