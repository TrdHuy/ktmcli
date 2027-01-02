# Ra chiêu, trạng thái, tự đánh, thuốc, phím tắt và quyết đấu.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_results,
		check_casting,
		check_shortcuts,
		check_status,
		check_assist,
		check_retarget,
		check_preferences,
		check_supplies,
		check_medicine_notice,
		check_auto_panel,
		check_pickers,
		check_mount_state,
		check_conditions,
		check_duel,
		check_fight,
		check_hotkeys,
		check_aid,
		check_quest_target_wire]

func pack_cases() -> Array[Callable]:
	return [check_skill_tree]

func check_status():
	preload("res://tests/skill_sync.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/driver.gd"),preload("res://src/infra/network/proto.gd"),
		preload("res://src/game/quickbar.gd"))
	var status = preload("res://src/game/effects.gd").new()
	var codec = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.role_id = 7
	driver.character = {1:7}
	var skills := {"9":{"Name":"Sample","FullDesc":"","Icon":"badge","IsArua":false}}
	var icons := {"badge":[0,0,45,45]}
	var event := {1:8,2:9,3:21,4:100,5:65100,6:3,7:1,8:""}
	driver.ingest(packed_frame(45015,codec.encode("g2_c_sprite_buff",event)))
	assert(driver.take_status().is_empty())
	event[1]=7
	var frame := packed_frame(45015,codec.encode("g2_c_sprite_buff",event))
	driver.ingest(frame+frame)
	assert(driver.character[36].size()==1)
	status.start(skills,icons,driver.character[36],200)
	for tick in 5:
		assert(status.visible(200).is_empty())
	assert(status.visible(200)[0].timer=="1:04")
	for update in driver.take_status():
		status.receive(skills,icons,update,200)
	assert(status.visible(1200)[0].timer=="1:03")
	assert(status.visible(65200).is_empty() and status.visuals.is_empty())
	event[5]=-1
	status.receive(skills,icons,event,90000)
	assert(status.visible(120000)[0].timer=="15:20")
	status.reset()
	skills["9"].IsArua = true
	event[5]=8500
	status.receive(skills,icons,event,100)
	assert(status.visible(2200)[0].timer=="")
	event[7]=0
	driver.ingest(packed_frame(45015,codec.encode("g2_c_sprite_buff",event)))
	status.receive(skills,icons,driver.take_status()[0],2400)
	assert(driver.character[36].is_empty() and status.visible(2400).is_empty())
	assert(status.clock(86499)=="1 ngày" and status.clock(3700)=="1 giờ")
	driver.drop()
	driver.free()
	preload("res://tests/buff_panel.gd").check(root,status,preload("res://src/ui/overlay.gd").new())
	print("PASS skill status initial, add, replace, countdown, aura and remove")

func check_shortcuts():
	var quick = preload("res://src/game/quickbar.gd")
	var proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var hand := {"WeaponLimit":11,"ID":1,"Type":1,"FactionID":0,"SubID":0}
	var sword := {"WeaponLimit":12,"ID":2,"Type":1,"FactionID":2,"SubID":3}
	var config := {"1":hand,"2":sword}
	assert(quick.arrange(config,"",-1)[0]==1)
	assert(quick.arrange(config,"-1|9|999|bad|-1|-1|-1|-1|-1|-1",12)==[2,2,999,-1,-1,-1,-1,-1,-1,-1])
	assert(quick.level({3:0,6:1})==0 and quick.level({3:5,6:2})==7)
	assert(quick.level({3:255,6:1})==0)
	assert(quick.usable(hand,{},0,0))
	assert(quick.validate(hand,{},0,0)=="")
	assert(quick.validate(sword,{},2,3).contains("Kiếm"))
	assert(quick.validate(sword,{"Category":12},2,1).contains("Hệ phái"))
	for kind in 3:
		var stats := [25,25,25]
		var cost := {1281:{"values":[25,0,0]}}
		assert(quick.resources({"SkillCostType":kind},cost,stats)=="")
		stats[kind] = 24
		assert(quick.resources({"SkillCostType":kind},cost,stats)!="")
	assert(quick.needs_target({"IsSkillNoTarget":false,"Type":1,"TargetType":"enemy"}))
	assert(not quick.needs_target({"IsSkillNoTarget":false,"Type":4,"TargetType":"enemy"}))
	assert(not quick.usable(sword,{},2,3))
	assert(not quick.usable(sword,{"Category":12},2,1))
	assert(quick.usable(sword,{"Category":12},2,3))
	driver.active = true
	driver.character = {1:7}
	var pair := PackedByteArray()
	proto.append_value(pair,1,"int",8)
	for id in [2,101]:
		proto.append_value(pair,2,"skill_data",{2:id,3:7,4:1000,5:5000})
	driver.ingest(packed_frame(45000,pair))
	var learned:Array = driver.character[28]
	assert(driver.character[49]==8 and learned.size()==2)
	var payload := proto.encode("g2_c_skill_cooldown",{1:2,2:5000,3:8000})
	driver.ingest(packed_frame(45011,payload))
	assert(quick.cooldown(learned,2,8000).left==5)
	driver.ingest(server_frame(45024,"101:bad"))
	assert(learned[0][4]==0 and learned[1][4]==1000)
	assert(quick.cooldown(learned,2,20000).left==0)
	driver.drop()
	driver.free()
	print("PASS shortcuts by weapon, renewal, cooldown and exclusion")

func check_casting():
	var hunt = preload("res://src/game/hunt.gd").new()
	var world := {"monsters":{10:{6:50,7:0,9:50,11:23,12:1,17:0},
		11:{6:60,7:0,9:50,11:42,12:1,17:0},12:{6:40,7:0,9:0,11:42,12:1,17:0}},"camp":0}
	var objective := {"type":"monster","id":42}
	assert(hunt.tick(0,false,objective,world,Vector2.ZERO,false).attack==11)
	assert(hunt.tick(199,false,objective,world,Vector2.ZERO,false).is_empty())
	world.monsters.erase(11)
	assert(hunt.tick(200,false,objective,world,Vector2.ZERO,false).is_empty())
	assert(hunt.tick(250,true,objective,world,Vector2.ZERO,true).stop)
	assert(hunt.tick(1249,true,objective,world,Vector2.ZERO,false).is_empty())
	assert(hunt.tick(1250,true,objective,world,Vector2.ZERO,false).report)
	var cast = preload("res://src/game/casting.gd").new()
	var monsters := {
		1:{6:10,7:0,9:0,12:1,17:0},2:{6:20,7:0,9:1,12:0,17:0},
		3:{6:30,7:0,9:1,12:1,17:10},4:{6:40,7:0,9:1,12:-1,17:0},
		5:{6:801,7:0,9:1,12:1,17:0},6:{6:800,7:0,9:1,12:1,17:0}}
	assert(cast.closest(monsters,0,Vector2.ZERO)==6)
	monsters.erase(6)
	assert(cast.closest(monsters,0,Vector2.ZERO)==-1)
	var book = preload("res://src/game/spells.gd").new({"skills":{"2":{"ID":2,"Type":5,"AttackRadius":140,
		"IsSkillNoTarget":false,"TargetType":"enemy","WeaponLimit":12,"FactionID":0,"SubID":0,"RawPropertiesConfig":"test"}},"curves":{}})
	var session := {"monsters":monsters,"camp":0,"faction":0,"route":0,"now":101000,
		"learned":[{2:2,3:1,4:100000,5:5000,6:0}],"vitals":{"values":[10,20,30]}}
	var weapon := {"Category":12}
	assert(cast.prepare(2,book,weapon,session,Vector2.ZERO,2,false).warning.contains("phục hồi"))
	session.now = 105000
	assert(cast.prepare(2,book,weapon,session,Vector2.ZERO,2,false).warning.contains("mục tiêu"))
	var free_cast:Dictionary = cast.prepare(2,book,weapon,session,Vector2.ZERO,3,false,-1,{},true)
	assert(free_cast.target==-1 and free_cast.direction==3 and cast.waiting)
	cast.resolve(0)
	assert(cast.prepare(2,book,weapon,session,Vector2(300,0),2,false).stop==120)
	assert(cast.prepare(2,book,weapon,session,Vector2(751,0),2,true).target==5)
	assert(cast.waiting and cast.resolve(3)=="Nội lực không đủ!" and not cast.waiting)
	var peer := {"id":66,"point":Vector2(160,0)}
	assert(cast.prepare(2,book,weapon,session,Vector2.ZERO,2,false,-1,peer).stop==120)
	assert(cast.prepare(2,book,weapon,session,Vector2(80,0),2,true,-1,peer).target==66)
	var driver = preload("res://src/infra/network/driver.gd").new()
	var codec = preload("res://src/infra/network/proto.gd")
	driver.active = true
	driver.role_id = 7
	driver.ingest(packed_frame(45009,codec.encode("g2_c_use_skill_result",{1:3})))
	driver.ingest(packed_frame(45010,codec.encode("g2_c_use_skill",{1:7,2:3,3:2,4:100,5:200})))
	var events:Array = driver.take_casts()
	assert(events.size()==2 and events[0].result==3 and events[1].point==Vector2(100,200))
	driver.drop()
	driver.free()
	print("PASS casting range, target, cooldown, refusal and server action")

func check_results():
	var driver = preload("res://src/infra/network/driver.gd").new()
	var proto = preload("res://src/infra/network/proto.gd")
	var hits = preload("res://src/game/hits.gd").new()
	driver.role_id = 7
	driver.character = {1:7,16:120}
	driver.active = true
	driver.population.monsters[80] = {6:110,7:210,9:450}
	driver.peers[9] = {16:100}
	var first := proto.encode("skill_result",{1:7,2:80,3:5,4:50,5:377})
	var batch := PackedByteArray()
	for row in [{1:7,2:80,3:1,5:377},{1:80,2:7,3:4,4:55,5:70},{1:9,2:80,3:4,4:100,5:0},{1:80,2:9,3:4,4:11,5:80},{1:80,2:7,3:0,5:0}]:
		proto.append_value(batch,1,"skill_result",row)
	driver.ingest(packed_frame(45014,first)+packed_frame(45022,batch))
	assert(driver.character[16]==70 and driver.peers[9][16]==80)
	assert(driver.population.monsters[80][9]==0 and driver.population.changed)
	var events:Array = driver.take_hits()
	assert(events.size()==3 and events[0].hp==377)
	for event in events:
		hits.queue(event,Vector2(100,100))
	var labels:Array = hits.advance(0,Vector2.ZERO)
	assert(labels.size()==2 and labels[0].text=="50" and labels[0].size==46)
	assert(labels[1].text=="55" and labels[1].size==30 and labels[1].color.r==1)
	assert(hits.advance(99,Vector2.ZERO).size()==2)
	assert(hits.advance(100,Vector2.ZERO)[2].text=="Né")
	assert(hits.advance(1500,Vector2.ZERO).size()==1)
	assert(hits.advance(1600,Vector2.ZERO).is_empty())
	driver.drop()
	driver.free()
	print("PASS single and grouped hits, HP authority, filter, delay and lifetime")

func check_retarget():
	var hunt = preload("res://src/game/hunt.gd").new()
	for row in [[0,1002,false,false],[4999,1002,false,false],[5000,101,false,true],
			[5000,100,false,false],[0,0,true,true]]:
		assert(hunt.recover(row[0],row[1],row[2])==row[3])
	var units := {4:{6:50,7:0,9:100,11:454,12:2,17:0},5:{6:80,7:0,9:100,11:454,12:2,17:0}}
	var quest := {"type":"monster","id":454}
	var state := {"monsters":units,"camp":1}
	assert(hunt.tick(0,false,quest,state,Vector2.ZERO,false).attack==4)
	hunt.path_failed(4)
	units[4][9] = 99
	assert(hunt.tick(200,false,quest,state,Vector2.ZERO,false).attack==4)
	hunt.path_failed(4)
	assert(hunt.tick(400,false,quest,state,Vector2.ZERO,false).attack==5)
	assert(hunt.tick(5400,false,quest,state,Vector2.ONE,false,true).attack==5)
	units[5][9] = 50
	assert(hunt.tick(5600,false,quest,state,Vector2.ONE,false).attack==5)
	assert(hunt.ignored.is_empty())
	assert(hunt.tick(10600,false,quest,state,Vector2.ONE,false).attack==4)
	print("PASS stationary recovery, failed path, movement and HP progress")

func check_preferences():
	preload("res://tests/auto_settings.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/session.gd"))
	const Auto = preload("res://src/game/automation.gd")
	var prefs = preload("res://src/infra/network/preferences.gd").new()
	prefs.load_role("")
	assert(prefs.needs_save and prefs.accepts() and prefs.data[1][2]==50 and prefs.data[3][2]==800)
	var encoded:String = prefs.encode()
	prefs.load_role(encoded)
	assert(not prefs.needs_save and prefs.data==prefs.defaults())
	prefs.data[1][15] = false
	prefs.data[3][4] = [2,3,4,5,-1]
	prefs.load_role(prefs.encode())
	assert(not prefs.accepts() and prefs.data[3][4]==[2,3,4,5,-1])
	var trained := [{2:2,3:1,6:0},{2:3,3:2,6:0},{2:4,3:4,6:1},{2:5,3:0,6:3}]
	var skills := {"2":{"Type":1,"IsArua":false},"3":{"Type":3,"IsArua":false},
		"4":{"Type":1,"IsArua":true},"5":{"Type":1,"IsArua":false}}
	assert(Auto.selections(prefs.data[3][4],trained,skills)==[2,-1,-1,-1,-1])
	for start in [183,385]:
		assert(not Auto.crystal_allowed(start-1,0) and not Auto.crystal_allowed(start+12,1))
		for i in 12:
			assert(Auto.crystal_allowed(start+i,i+1) and not Auto.crystal_allowed(start+i,i+2))
	print("PASS defaults, saved automation, combat skills and crystal bounds")

func check_supplies():
	var worker = preload("res://src/game/consumables.gd").new()
	var config = preload("res://src/infra/network/preferences.gd").defaults()
	config[1][12] = 7
	config[1][13] = 8
	var state := {"auto_config":config,"effects":null,"goods":[],"vitals":{"values":[50,30],"limits":[100,60]}}
	var items := {"7":{"Name":"A"},"8":{"Name":"B"}}
	for pair in [[1,10,20],[2,15,19],[3,15,21],[4,16,20]]:
		items[str(pair[0])] = {"Name":"Food","MedicineProp":[{"MagicName":"lifegrow_v","Value":pair[1]},
			{"MagicName":"managrow_v","Value":pair[2]}]}
	for id in [1,2,3,4,7,8]:
		state.goods.append({1:id+100,2:id,9:1})
	assert(worker.tick(0,state,items,true).uses==[[103],[107,108]])
	assert(worker.tick(999,state,items,true).is_empty())
	state.vitals.values[0] = 51
	assert(worker.tick(1000,state,items,true).uses==[[108]])
	state.effects = [{1:100020}]
	assert(worker.tick(2000,state,items,true).uses==[[108]])
	state.goods.clear()
	assert(worker.tick(3000,state,items,true).messages==["Không tìm thấy B!"])
	assert(worker.tick(4000,state,items,true).messages.is_empty())
	state.effects = []
	assert(worker.tick(6000,state,items,true).messages==["Không tìm thấy thức ăn!"])
	assert(worker.tick(14000,state,items,true).messages.is_empty(),"mỗi lượt tự đánh chỉ báo hết thức ăn, hết thuốc một lần")
	# Tự đánh tắt: không báo, có thức ăn thì vẫn ăn (KiemTheMobile#543).
	config[1][1] = false
	for now in range(20000,80000,1000):
		assert(worker.tick(now,state,items,false).get("messages",[]).is_empty(),"tự đánh tắt thì không báo hết thức ăn")
	state.goods = [{1:101,2:1,9:1}]
	assert(worker.tick(80000,state,items,false).uses==[[101]],"tự đánh tắt vẫn tự ăn")
	state.goods = [{1:101,2:1,9:0}]
	assert(worker.tick(90000,state,items,false).messages.is_empty(),"chồng đã hết không tính là có thức ăn")
	# Lượt tự đánh mới, hoặc ăn hết phần vừa nhặt, thì báo lại một lần.
	assert(worker.tick(100000,state,items,true).messages==["Không tìm thấy thức ăn!"])
	state.goods[0][9] = 1
	assert(worker.tick(110000,state,items,true).uses==[[101]])
	state.goods.clear()
	assert(worker.tick(120000,state,items,true).messages==["Không tìm thấy thức ăn!"])
	config[1][4] = false
	assert(worker.tick(130000,state,items,true).messages.is_empty())
	print("PASS food buff, dual stat priority, HP/MP thresholds, notice throttle and automation off")

# Hết thuốc chọn sẵn: mỗi loại báo một lần (KiemTheMobile#546).
func check_medicine_notice():
	var worker = preload("res://src/game/consumables.gd").new()
	var config = preload("res://src/infra/network/preferences.gd").defaults()
	config[1].merge({2:50,3:50,4:false,12:7,13:8},true)
	var state := {"auto_config":config,"effects":null,"goods":[],"vitals":{"values":[10,60],"limits":[100,60]}}
	var items := {"7":{"Name":"A"},"8":{"Name":"B"},"9":{"Name":"C"}}
	var clock := [0]
	# Mọi câu báo trong 60 giây, và số lần dùng thuốc.
	var minute := func(fighting:bool) -> Array:
		var words := []
		var used := 0
		for i in 60:
			clock[0] += 1000
			var result:Dictionary = worker.tick(clock[0],state,items,fighting)
			words.append_array(result.messages)
			used += result.uses.size()
		return [words,used]
	assert(minute.call(false)==[["Không tìm thấy A!"],0],"tự đánh tắt: hết thuốc báo một lần")
	assert(minute.call(false)==[[],0],"tình trạng chưa đổi thì không báo lại")
	state.vitals.values[0] = 90
	minute.call(false)
	state.vitals.values[0] = 10
	assert(minute.call(false)==[[],0],"máu lên rồi lại tụt, vẫn chưa có thuốc")
	state.vitals.values[1] = 10
	assert(minute.call(false)==[["Không tìm thấy B!"],0],"loại kia hết thì chỉ báo loại đó")
	state.goods = [{1:101,2:7,9:2}]
	assert(minute.call(false)==[[],60],"có thuốc thì vẫn tự dùng khi tự đánh tắt")
	state.goods[0][9] = 0
	assert(minute.call(false)==[["Không tìm thấy A!"],0],"có lại rồi hết thì báo thêm một lần")
	assert(minute.call(true)==[["Không tìm thấy A, B!"],0],"lượt tự đánh mới: câu gộp hai loại báo một lần")
	assert(minute.call(false)==[[],0],"tắt tự đánh thì không báo lại")
	config[1][12] = 9
	assert(minute.call(false)==[["Không tìm thấy C!"],0],"đổi loại thuốc thì báo loại mới")
	config[1][12] = 7
	assert(minute.call(false)==[["Không tìm thấy A!"],0],"chọn lại loại cũ cũng là đổi loại")
	config[1][1] = false
	assert(minute.call(true)==[[],0],"không bật tự dùng thuốc thì không báo")
	print("PASS hết thuốc mỗi loại báo một lần, báo lại khi có rồi hết, đổi loại hoặc lượt tự đánh mới")

func check_auto_panel():
	var prefs = preload("res://src/infra/network/preferences.gd").new()
	var menu = preload("res://src/ui/auto_panel.gd").new()
	get_root().add_child(menu)
	var source:Dictionary = prefs.defaults()
	source[1][11] = [24,-1,-1,-1,-1]
	source[1][12] = 101
	source[4][2] = 107
	menu.open(source)
	menu.fields[0][2].button_pressed = false
	menu.finish(false)
	assert(menu.events.is_empty() and source[1][1])
	menu.open(source)
	menu.select(1)
	assert(menu.pages[1].visible and not menu.pages[0].visible)
	for slot in menu.fields:
		if slot[0]==2 and slot[1]==2:
			slot[2].value = 1100
		if slot[0]==3 and slot[1]==3:
			slot[2].button_pressed = false
	menu.finish(true)
	prefs.data = menu.events[0].values
	prefs.load_role(prefs.encode())
	assert(prefs.data[2][2]==1000 and prefs.data[3][3]==2)
	assert(prefs.data[1][11]==source[1][11] and prefs.data[1][12]==101 and prefs.data[4][2]==107)
	assert(source[2][2]==800 and source[3][3]==1)
	var ignored = preload("res://src/ui/ignored_items.gd").new()
	root.add_child(ignored)
	preload("res://tests/ignored_items.gd").check(ignored,prefs)
	ignored.free()
	menu.free()
	print("PASS automation menu bounds, mode, cancellation and untouched fields")

func check_pickers():
	const Config = preload("res://src/game/automation.gd")
	var skills := {}
	var learned := []
	for id in range(1,8):
		learned.append({2:id,3:0 if id==5 else 1})
		skills[str(id)] = {"ID":id,"Type":3 if id==2 else 5,"IsArua":id==3,"Name":"A","Icon":"b",
			"WeaponLimit":12 if id==4 else 11,"FactionID":1 if id>=6 else 0,"SubID":2 if id==7 else 0}
	var items := {}
	for i in range(4):
		items[str(i)] = {"Name":"HP","IconBundleDir":"a","Icon":"b","MedicineProp":[
			{"MagicName":"lifepotion_v" if i!=2 else "manapotion_v"}]}
	var goods := [{2:1,9:1},{2:1,9:2},{2:2,9:1},{2:3,9:0}]
	var result := Config.choices(learned,skills,{}, {},1,1,items,goods,{})
	assert(result.skills.size()==2 and result.skills[0].id==1 and result.skills[1].id==6)
	assert(result.hp.size()==1 and result.hp[0].id==1 and result.mp.size()==1 and result.mp[0].id==2)
	var menu = preload("res://src/ui/auto_panel.gd").new()
	get_root().add_child(menu)
	var source:Dictionary = preload("res://src/infra/network/preferences.gd").defaults()
	menu.open(source,result)
	for button in [0,5,6,8]:
		menu.show_choices(menu.slots[button])
		menu.grid.get_child(0 if button in [5,6] else 1).pressed.emit()
	menu.finish(true)
	var data:Dictionary = menu.events[0].values
	assert(data[1][11][0]==1 and data[1][12]==1 and data[1][13]==2 and data[3][4][1]==1)
	# Only the two skill lists are shared in memory with the open Unity panel.
	assert(source[1][12]==-1 and source[1][11][0]==1)
	preload("res://tests/auto_fight.gd").run(root,menu,Config,preload("res://src/infra/network/preferences.gd"),preload("res://src/infra/network/session.gd"))
	menu.free()
	print("PASS spell and potion filters and five separate slots per mode")

func check_conditions():
	const Codec = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.alive = true
	game.hero = Vector2(10,20)
	var states = game.conditions
	for id in [9,21,5]:
		driver.ingest(packed_frame(45021,Codec.encode("g2_c_sprite_series_state",{1:9,2:id,3:1.0,4:1})))
	game.apply_motion(driver.take_motion())
	assert(not states.move_allowed() and states.action_allowed() and states.tint()==Color("ffa229"))
	states.advance(0.75)
	states.change({2:21,3:1.0,4:1},game.hero,game.motion)
	states.advance(0.25)
	assert(states.move_allowed() and states.tint()==Color("149900"))
	states.change({2:13,3:1.0,4:1},game.hero,game.motion)
	assert(states.move_allowed() and not states.steer_allowed() and not states.action_allowed())
	states.change({2:13,4:0},game.hero,game.motion)
	for id in [2,6,10,12,18]:
		states.change({2:id,3:1.0,4:1},game.hero,game.motion)
		assert(not states.action_allowed() and not states.move_allowed())
		states.change({2:id,4:0},game.hero,game.motion)
	game.apply_motion([{"condition":{2:15,3:1.0,4:1,5:51,6:60}}])
	for expected in [Vector2(30,40),Vector2(51,60)]:
		states.advance(0.5)
		game.hero = game.posture.advance(game.hero,game.motion,0.5,false)
		assert(game.hero==expected)
	assert(states.active.is_empty() and not game.posture.flying)
	assert(states.tint()==Color.WHITE and states.steer_allowed())
	states.change({2:26,3:4.0,4:1},game.hero,game.motion)
	assert(not states.active)
	game.free()
	driver.free()
	print("PASS role restrictions, refresh, tint order, removal and pull")

func check_mount_state():
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,54:false}
	driver.peers[34] = {"appearance":[1,0,1,-1,3459],54:false}
	for item in ["9:1","34:1","9:bad","34:bad","19:0"]:
		driver.ingest(packed_frame(50046,item.to_utf8_buffer()))
	assert(driver.character[54] and driver.peers[34][54])
	var changes:Array = driver.take_motion()
	assert(changes.size()==1 and changes[0].mounted and changes[0].gear[4]==3459)
	driver.ingest(packed_frame(50046,"9:0".to_utf8_buffer()))
	assert(not driver.character[54] and driver.peers[34][54])
	driver.free()
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.visuals = {"parts":{"Rider":{"1":"horse01"},"MaleHead":{"1":"helm11"},"MaleArmor":{"1":"armor01"}}}
	game.items = {"3459":{"ResMale":1},"3419":{"ResMale":1},"3172":{"ResMale":1}}
	game.inventory.entries = [{2:3459,3:10},{2:3419,3:0},{2:3172,3:1}]
	game.update_suit()
	assert(game.suit.Rider=="" and game.suit.Head=="helm11" and game.suit.Armor=="armor01")
	game.alive = true
	assert(game.mount_warning().is_empty())
	game.conditions.active[6] = 3.0
	assert(game.mount_warning().contains("khống chế"))
	game.conditions.active.clear()
	game.riding = true
	game.update_suit()
	assert(game.suit.Rider=="horse01")
	game.inventory.entries.clear()
	assert(game.mount_warning().contains("chưa trang bị"))
	game.free()
	print("PASS local and nearby mount status by role and equipped slots")

func check_duel():
	preload("res://tests/combat_order.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/preferences.gd").defaults(),AidTransport,preload("res://src/infra/network/proto.gd"),
		preload("res://src/infra/network/session.gd"))
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	var box = preload("res://src/ui/message_box.gd").new()
	root.add_child(box)
	for ok in [false,true]:
		driver.ingest(server_frame(50034,"75:Leader"))
		box.present(driver.prompts.pop_front())
		box.reply(ok)
		assert(driver.duel.request(box.events.pop_front(),{},[])==[50035,"75:"+str(int(ok))])
		assert(driver.duel.opponent==-1)
	assert(not driver.duel.request({"role":75},{},[]))
	assert(driver.duel.request({"role":75},{75:{}},[])==[50034,"75"])
	driver.ingest(server_frame(50036,"75:Leader"))
	assert(driver.duel.opponent==75)
	driver.ingest(server_frame(50037,"9:75:Leader"))
	assert(driver.duel.opponent==-1 and driver.duel.result.winner==9)
	driver.ingest(server_frame(50037,"-1:75:Leader"))
	assert(not driver.duel.result)
	driver.ingest(server_frame(50053,"75:Leader")+server_frame(50053,"75:Leader"))
	assert(driver.duel.hostile.size()==1)
	driver.ingest(server_frame(50054,"75:Leader"))
	assert(not driver.duel.hostile)
	box.free()
	driver.free()

func check_fight():
	var field = preload("res://src/game/field.gd").new()
	root.add_child(field)
	field.map_id = 6
	var box = preload("res://src/ui/message_box.gd").new()
	root.add_child(box)
	var data := {"role":75,"name":"Peer","points":0}
	assert(field.confirm_fight(data).has("warning"))
	field.nearby_ids = {75:{}}
	for free in [true,false]:
		field.tables = {"rules":{"6":{"FreePK":free}}}
		for own in [0,20]:
			field.pk_value = own
			for other in [0,20]:
				data.points = other
				var prompt:Dictionary = field.confirm_fight(data)
				assert(prompt[4].contains("sẽ làm")== (not free and not (other>0 and own==0)))
				box.present(prompt)
				box.reply(false)
				assert(not box.events)
				box.present(prompt)
				box.reply(true)
				assert(box.events.pop_front()=={"op":"fight","role":75,"confirmed":true})
	box.free()
	field.free()

func check_aid():
	preload("res://tests/aid.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		AidTransport,preload("res://src/infra/network/proto.gd"))
	var aid = preload("res://src/game/aid.gd").new()
	var cast = preload("res://src/game/casting.gd").new()
	var state := {"group_id":-1,"role":9,"faction":5,"route":0,"now":9000,"learned":[],
		"members":{7:{"hp":49,"max_hp":100}},"vitals":{"values":[49,100,100],"limits":[100,100,100]},
		"auto_config":{1:{5:true,6:50,7:true}}}
	var people := {7:{"point":Vector2(600,0),"hp":49}}
	var skills := {}
	for id in [98,110,839,861,120,121]:
		skills[str(id)] = {"ID":id,"Type":2,"AttackRadius":600,"TargetType":{98:"ally",110:"revivable"}.get(id,"self"),
			"IsSkillNoTarget":false,"WeaponLimit":0,"FactionID":0,"SubID":0,"RawPropertiesConfig":"test"}
		state.learned.append({2:id,3:1,4:0,5:0,6:0})
	var book = preload("res://src/game/spells.gd").new({"skills":skills,"curves":{}})
	assert(aid.recipient(98,state,people,Vector2.ZERO)==9)
	state.group_id = 8
	assert(aid.recipient(98,state,people,Vector2.ZERO)==-1)
	people[7].point.x = 599
	state.members[7].hp = 50
	assert(aid.recipient(98,state,people,Vector2.ZERO)==-1)
	state.members[7].hp = 49
	var choice:Dictionary = aid.select(0,state,book,people,Vector2.ZERO,{},{})
	assert(choice.id==98 and choice.target==7)
	cast.selected = 60
	assert(cast.prepare(98,book,{},state,Vector2.ZERO,2,false,7).target==7 and cast.selected==60)
	assert(not aid.select(999,state,book,people,Vector2.ZERO,{},{}))
	people[7].hp = 0
	people[7].point.x = 500
	assert(not aid.select(1000,state,book,people,Vector2.ZERO,{},{}))
	people[7].point.x = 499
	assert(aid.select(2000,state,book,people,Vector2.ZERO,{},{}).id==110)
	state.faction = 1
	assert(not aid.select(9999,state,book,people,Vector2.ZERO,{},{}))
	assert(aid.select(10000,state,book,people,Vector2.ZERO,{120:true},{}).id==121)
	assert(not aid.select(20000,state,book,people,Vector2.ZERO,{120:true,121:true},{}))

func check_quest_target_wire():
	preload("res://tests/auto_target.gd").run(root,preload("res://src/game/auto_target.gd"),preload("res://src/game/hunt.gd"),
		preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),preload("res://src/infra/network/driver.gd"))
	var proto = preload("res://src/infra/network/proto.gd")
	var picker = preload("res://src/game/casting.gd").new()
	var hunt = preload("res://src/game/hunt.gd").new()
	var units := {}
	for entry in [[1001,456,40,0],[1002,454,90,0],[1003,454,10,10]]:
		var frame:PackedByteArray = proto.encode("monster_data",{1:entry[0],6:entry[2],9:100,11:entry[1],12:2,17:entry[3]})
		units[entry[0]] = proto.decode("monster_data",frame,[1])
	assert(picker.closest(units,1,Vector2.ZERO)==1001)
	assert(hunt.target(units,454,1,Vector2.ZERO)==1002)
	units.erase(1002)
	assert(hunt.target(units,454,1,Vector2.ZERO)==-1)
	hunt.clear()
	assert(picker.closest(units,1,Vector2.ZERO)==1001)
	print("PASS dynamic NPC excluded and quest monster required")

func check_hotkeys():
	preload("res://tests/combat_run.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/preferences.gd").defaults())
	preload("res://tests/combat_run.gd").ring(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/preferences.gd").defaults())
	preload("res://tests/combat_run.gd").steering(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),
		preload("res://src/infra/network/preferences.gd").defaults())
	preload("res://tests/combat_run.gd").untargeted(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"),preload("res://src/ui/notifications.gd"),
		preload("res://src/infra/network/preferences.gd").defaults())
	preload("res://tests/skill_buttons.gd").integration(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"))
	preload("res://tests/skill_buttons.gd").run(root,preload("res://src/game/skill_buttons.gd"),preload("res://src/ui/skill_bar.gd"))
	const Quick = preload("res://src/game/quickbar.gd")
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,4:1,45:2,31:"-1_0"}
	var bar := [1,-1,-1,21,-1,-1,-1,-1,-1,-1]
	var skills := {}
	var learned := []
	for i in range(20,28):
		learned.append({2:i,3:0 if i==25 else 1,6:0})
		skills[str(i)] = {"ID":i,"Name":str(i),"Type":3 if i==26 else (4 if i==23 else 1),
			"FactionID":2 if i==27 else 1,"SubID":2,"IsArua":i==24,"TargetType":"enemy" if i==22 else "self"}
	var groups := Quick.choices(learned,skills,bar,20,{},1,2)
	assert(groups[0].size()==2 and groups[1].size()==2 and groups[2][0].id==24)
	var panel = preload("res://src/ui/hotkeys.gd").new()
	root.add_child(panel)
	panel.open({"slots":[{},{},{},{},{},{},{},{},{}],"groups":groups})
	assert(not panel.chooser.visible)
	panel.buttons[1].pressed.emit()
	panel.row.get_child(0).find_children("*","Button",true,false)[0].pressed.emit()
	assert(not panel.chooser.visible and panel.visible)
	var event:Dictionary = panel.events.pop_front()
	assert(event.id==22 and event.index==1)
	var save = driver.hotkeys
	save.change(Quick.assign(bar,"-1_0",1,22),driver.character,100)
	save.change(Quick.assign(bar,"-1_0",1,23),driver.character,900)
	save.change(Quick.assign(bar,"20_1",8,24),driver.character,1000)
	assert(not save.due(driver.character,1899))
	assert(save.due(driver.character,1900)==[[45002,"1|23|-1|21|-1|-1|-1|-1|-1|-1"]])
	assert(save.due(driver.character,2000)==[[45003,"24_1"]])
	save.change(Quick.assign(bar,"24_1",-1,-1),driver.character,2200)
	assert(driver.character[31]=="1_0" and save.pending.size()==2)
	driver.ingest(packed_frame(50003,Proto.encode("role_faction_changed",{1:9,2:5,3:1})))
	assert(not save.due(driver.character,3200) and driver.character[31]=="-1_0")
	panel.free()
	driver.free()

func check_skill_tree():
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var school:Dictionary = JSON.parse_string(archive.read_file("visuals.json").get_string_from_utf8()).factions["5"]
	var spell_data:Dictionary = JSON.parse_string(archive.read_file("spells.json").get_string_from_utf8())
	var catalog:Dictionary = spell_data.skills
	var symbols:Dictionary = JSON.parse_string(archive.read_file("symbols.json").get_string_from_utf8())
	archive.close()
	preload("res://tests/skill_tree.gd").run(root,preload("res://src/game/skill_tree.gd"),preload("res://src/ui/skill_tree.gd"),preload("res://src/game/spells.gd"),preload("res://src/ui/item_details.gd"),spell_data,symbols,school)
	var actual = preload("res://src/game/skill_tree.gd").new()
	actual.load_rows(school,2,12,4,[{2:107,3:1,6:0,7:true}],catalog,1)
	assert(actual.view().rows.is_empty())
	actual.choose(2)
	actual.adjust(0,1)
	assert(actual.order()=={"route":2,"changes":{107:1}})
	const Proto = preload("res://src/infra/network/proto.gd")
	var tree = preload("res://src/game/skill_tree.gd").new()
	var panel = preload("res://src/ui/skill_tree.gd").new()
	root.add_child(panel)
	var skills := {}
	var rows := []
	for id in [1,2,98,107,106,96]:
		skills[str(id)] = {"Name":str(id),"RequireLevel":30 if id==98 else 10,"MaxSkillLevel":20}
		rows.append({2:id,3:1,6:2,7:id!=106})
	var faction := {"Subs":{"1":{"ID":1,"Name":"A","SkillIDs":[96,98]},"2":{"ID":2,"Name":"B","SkillIDs":[107,106,98]}}}
	tree.load_rows(faction,2,12,4,rows,skills,1)
	assert(tree.view().rows.size()==1 and not tree.view().rows[0].more)
	tree.choose(1)
	tree.adjust(0,1)
	assert(not tree.added)
	tree.choose(2)
	panel.display(tree.view())
	assert(panel.tabs.get_child_count()==3 and not panel.cells[0].more.disabled)
	for index in [0,0,0,1,2]:
		tree.adjust(index,1)
	var data = tree.order()
	assert(tree.remaining==2 and data=={"route":2,"changes":{107:2}})
	var encoded = Proto.encode("c2_g_distribute_skill_point",{1:data.route,2:data.changes})
	assert(Proto.decode("c2_g_distribute_skill_point",encoded)[2]=={107:2})
	for i in 3:
		tree.adjust(0,-1)
	assert(not tree.order() and tree.remaining==4)
	tree.load_rows(faction,0,30,1,rows,skills,1)
	tree.choose(1)
	tree.adjust(0,1)
	tree.adjust(1,1)
	assert(tree.order().changes=={96:1} and tree.remaining==0)
	panel.free()

func check_assist():
	preload("res://tests/follow.gd").run(preload("res://src/game/follow.gd").new(),preload("res://src/game/selection.gd"))
	preload("res://tests/quick_items.gd").run(root,preload("res://src/game/quick_items.gd"),preload("res://src/ui/quick_items.gd"))
