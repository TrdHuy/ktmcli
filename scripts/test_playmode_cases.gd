extends SceneTree

const Travel = preload("res://src/game/world/travel.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Updates = preload("res://src/infra/network/updates.gd")
const Hunt = preload("res://src/game/hunt.gd")

func _initialize():
	verify.call_deferred()

func experience() -> bool:
	# Old level, old XP, new level, new XP, threshold, optional grant, shown gain.
	for row in [[36,968250,37,1293250,1494000,1698000,1698000],
		[37,1293850,38,1574850,1680000,1775000,1775000],
		[36,800,39,50,2000000,3200000,3200000],[36,200,36,400,1373000,200,200],
		[36,200,36,400,1373000,null,200],[36,968250,37,1293250,1494000,null,0],
		[36,200,36,400,1373000,0,0],[36,300,36,200,1373000,-100,0]]:
		var player := {1:73,5:row[0],9:row[1]}
		var text := "73:%d:%d:%d"%[row[2],row[3],row[4]]
		if row[5]!=null:
			text += ":%d"%row[5]
		var tips := Updates.experience(text.to_utf8_buffer(),player)
		assert(tips==(["Kinh nghiệm +%d"%row[6]] if row[6]>0 else []))
		assert(player[5]==row[2] and player[9]==row[3] and player[44]==row[4])
	return true

class RecoveryLog extends Logger:
	var messages := []

	func _log_message(message:String,error:bool) -> void:
		if not error and message.begins_with("[AutoFight]"):
			messages.append(message.strip_edges())

func recovery() -> bool:
	for row in [[0,1002,false,false],[4999,1002,false,false],[5000,101,false,true],
		[5000,100,false,false],[0,0,true,true]]:
		assert(Hunt.recover(row[0],row[1],row[2])==row[3])
	for cause in [[5000,100,false],[0,0,true],[5000,100,true]]:
		var hunt := Hunt.new()
		hunt.assigned = 321
		hunt.hp = 800
		hunt.previous = Vector2.ZERO if cause[1]>0 else Vector2.INF
		hunt.stationary = cause[1]
		if cause[2]:
			hunt.path_failed(321)
		var state := {"camp":1,"monsters":{321:{6:50,7:0,9:800,11:454,12:2,17:0}}}
		var log := RecoveryLog.new()
		OS.add_logger(log)
		var action := hunt.tick(cause[0],false,{"type":"monster","id":454},state,Vector2.ZERO,false,false,-1,64,101)
		OS.remove_logger(log)
		if OS.is_debug_build():
			var loops := 101 if cause[1]>0 else 0
			var expected := "[AutoFight] Target recovery map=64 target=321 skill=101 previousHp=800 currentHp=800"
			expected += " msSinceHpChangeOrRetarget=%d missTimeoutMs=5000 stationaryLoops=%d isMoving=False"%[cause[0],loops]
			expected += " missTimeoutReached=%s chasePathFailed=%s"%["True" if loops else "False","True" if cause[2] else "False"]
			assert(log.messages==[expected])
		else:
			assert(not log.messages)
		assert(action.is_empty() and hunt.ignored.has(321))
	return true

func portals() -> bool:
	for row in [[104,106,false,Travel.Action.WAIT],[106,106,false,Travel.Action.RETRY],
		[111,112,true,Travel.Action.WAIT],[112,112,true,Travel.Action.STOP]]:
		assert(Travel.wait_action(row[0],row[1],row[2])==row[3])
	for row in [[10,6230,5130,120,0,Travel.Action.WALK],[10,6230,5130,0,0,Travel.Action.NPC],
		[10,6230,5130,20,20,Travel.Action.NPC],[100,2710,1130,0,0,Travel.Action.WAIT],
		[100,2710,1130,120,0,Travel.Action.WALK],[1,-1,-1,50,50,Travel.Action.ITEM]]:
		var link := [22,55,row[1],row[2],0,0,row[0]]
		assert(Travel.action(link,Vector2(row[1]+row[3],row[2]+row[4]))==row[5])
	var route := preload("res://src/game/world/itinerary.gd").new()
	var graph := Travel.new({"items":{},"sets":[],"common":[[22,55,10,10,0,0,100]]})
	var bag := preload("res://src/game/inventory.gd").new()
	route.entering(0,73)
	assert(not route.loading)
	route.path = [47,52]
	route.entering(1,73)
	route.entered(2,74)
	assert(route.loading)
	route.entered(3,73)
	assert(route.tick(graph,bag.entries,52,Vector2.ZERO,false,3).is_empty())
	assert(not route.tick(graph,bag.entries,52,Vector2.ZERO,false,5).is_empty())
	route.path = [47,52]
	route.entering(6,73)
	route.stop()
	assert(not route.loading and not route.path)
	var old := 0
	for time in [10,20]:
		assert(not route.start(graph,[],22,[55],0))
		route.tick(graph,bag.entries,22,Vector2(10,10),false,time)
		var attempt := route.request_id(22,55)
		assert(attempt>0 and attempt!=old)
		if old:
			var deadline := route.deadline
			route.rejected(22,{"id":old,"goal":55},time)
			assert(route.deadline==deadline)
			route.rejected(22,{"id":attempt,"goal":55},time)
			assert(route.deadline<deadline)
		old = attempt
	route.entering(21,73)
	assert(route.request_id(22,55)==0)
	return true

func awards() -> bool:
	var driver := preload("res://src/infra/network/driver.gd").new()
	driver.role_id = 73
	var item := {1:73,2:73001,3:781,5:1,8:1,9:"1900-01-01 12$00$00"}
	driver.inventory_frame(130,Proto.encode("add_goods_data",item))
	driver.bind_goods({1:73,27:null})
	var rows:Array = driver.character[27]
	assert(rows.size()==1 and rows[0][1]==73001)
	rows[0][9] = 2
	driver.active = true
	for changes in [{},{2:73002},{1:74,2:74001}]:
		driver.inventory_frame(130,Proto.encode("add_goods_data",item.merged(changes,true)))
	assert(rows.size()==2 and rows[0][9]==2 and rows[1][1]==73002)
	driver.drop()
	driver.inventory_frame(130,Proto.encode("add_goods_data",item.merged({2:73003},true)))
	assert(driver.early_items.size()==1)
	driver.drop()
	driver.bind_goods({1:73,27:null})
	assert(not driver.character[27])
	driver.free()
	return true

func milestones() -> bool:
	var calendar := preload("res://src/game/calendar.gd")
	for args in [[5,20,true],[5,59,true],[5,60,false],[7,20,false]]:
		var warning := calendar.warning({"ID":args[0],"LevelJoin":60,"MsgTips":""},args[1],true)
		assert(("yêu cầu cấp 60" in warning)==args[2])
	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.tables = {"maps":{}}
	game.role_level = 41
	var npc := "Guide"
	var task := {"ID":263,"Title":npc+" 1/3","TaskClass":0,"PrevTask":262,"NextTask":-1,
		"SourceNPC":30001,"SourceMapCode":7,"MinLevel":42,"MaxLevel":100}
	game.journal = {"names":{"30001":npc},"tasks":{"262":task.merged({"ID":262,"NextTask":263},true),"263":task}}
	game.quest_updates([{"command":104,"history":[{1:0,2:262}],"tasks":[]}])
	assert(game.tracked.size()==1 and "Yêu cầu cấp độ" in game.tracked[0].detail and "42" in game.tracked[0].detail)
	game.tracked[0].detail += " fixture"
	game.quest_updates([])
	assert(game.tracked[0].detail.ends_with(" fixture"))
	game.role_level = 42
	game.quest_updates([])
	assert(game.tracked.size()==1 and npc in game.tracked[0].detail and not "Yêu cầu cấp độ" in game.tracked[0].detail)
	game.free()
	return true

func verify():
	assert(popup_touch())
	assert(experience() and recovery() and portals() and awards() and milestones() and actions())
	print("PASS play mode packet and UI boundary cases")
	quit()

func actions() -> bool:
	var slot := preload("res://src/ui/item_box.gd").new()
	root.add_child(slot)
	var clicks := []
	slot.pressed.connect(func(): clicks.append(true))
	slot.refresh_quantity(3)
	assert(slot.quantity_visible and slot.quantity==3)
	slot.refresh_quantity(1)
	assert(not slot.quantity_visible)
	slot.refresh_quantity(2)
	slot.display({},{},false)
	assert(not slot.quantity_visible)
	# The PlayMode harness invokes the listener directly, regardless of
	# whether an empty slot accepts user input.
	slot.pressed.emit()
	assert(clicks.size()==1)
	slot.free()
	var box := preload("res://src/ui/client_dialog.gd").new()
	root.add_child(box)
	var model := preload("res://src/flow/client_dialog.gd")
	box.frame.decorate(ImageTexture.create_from_image(Image.create_empty(700,457,false,Image.FORMAT_RGBA8)))
	box.layout(root.get_visible_rect().size)
	var ok := {"op":"retry"}
	var cancel := {"op":"exit_game"}
	box.present(model.message("Thử lại","A",ok))
	assert(box.frame.accept.visible and not box.frame.cancel.visible and box.frame.body.text=="Thử lại")
	assert(box.frame.accept.texture_normal.region==Rect2(0,402,160,55))
	box.frame.accept.pressed.emit()
	assert(not box.visible and box.events.pop_front()==ok)
	box.present(model.message("B","A",ok,cancel))
	assert(box.frame.accept.visible and box.frame.cancel.visible)
	box.frame.cancel.pressed.emit()
	box.frame.accept.pressed.emit()
	assert(not box.visible and box.events==[cancel])
	box.free()
	return true

func touch(point:Vector2,down:bool):
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = point
	event.pressed = down
	root.push_input(event,true)

func popup_touch() -> bool:
	var scene := preload("test_world_click.gd").Scene.new()
	root.add_child(scene)
	scene.view.layers.dynamic.hide()
	scene.view.layers.underlay.hide()
	var game = scene.field
	var pick = scene.game.world.targets.contact
	var point := root.get_visible_rect().size/2
	game.state = {"origin":point-Vector2(100,-100),"area":root.get_visible_rect()}
	game.stage.sprites.crowd.reset(true,{})
	pick.generation = game.stage.sprites.crowd.generation
	pick.residents = {7:{5:100,6:100}}
	assert(pick.hit(game,point).id==7)
	var panel := Panel.new()
	panel.position = point-Vector2(80,80)
	panel.size = Vector2(160,160)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	scene.view.layers.add_ui(panel,true)
	touch(point,true)
	assert(not pick.touches)
	panel.hide()
	touch(point,false)
	assert(not pick.pending)
	touch(point,true)
	assert(pick.touches.has(0))
	touch(point,false)
	assert(pick.pending.id==7)
	pick.cancel()
	touch(point,false)
	assert(not pick.pending)
	touch(point,true)
	assert(pick.touches.has(0))
	panel.show()
	touch(point,false)
	assert(not pick.pending)
	assert(not pick.touches)
	# Visual-only layers and clipped children must leave the NPC reachable.
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var child := Button.new()
	child.size = Vector2(64,64)
	child.position = Vector2(-128,0)
	panel.add_child(child)
	panel.position = point+Vector2(100,-32)
	panel.clip_contents = true
	touch(point,true)
	touch(point,false)
	assert(pick.pending.id==7)
	pick.cancel()
	touch(point,true)
	assert(pick.touches.has(0))
	panel.clip_contents = false
	touch(point,false)
	assert(not pick.pending and not pick.touches)
	child.hide()
	panel.position = point-Vector2(300,100)
	panel.scale = Vector2(2,1)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	assert(scene.view.layers.blocks_release(point))
	panel.hide()
	assert(not scene.view.layers.blocks_release(point))
	panel.free()
	scene.free()
	return true
