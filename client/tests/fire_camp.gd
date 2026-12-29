extends RefCounted

class Terrain:
	func walkable(_point:Vector2) -> bool: return true
	# An open map of 256 by 256 cells.
	func cells() -> Array:
		var mask := PackedByteArray()
		mask.resize(65536)
		mask.fill(1)
		return [mask,256,Vector2i(256,256)]

static func body(driver,command:int) -> PackedByteArray:
	var packet:PackedByteArray = driver.frames.pop_front()
	for i in packet.size():
		packet[i] ^= 0x8c
	assert(packet.decode_u16(4)==command)
	return packet.slice(11)

static func run(root,Field,config:Dictionary,Sender,codec,Session):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2.ZERO
	config[3][5] = true
	config[2][8] = false
	game.items = {"1":{"Name":"A","DetailType":1,"ParticularType":48},
		"2":{"Name":"B","DetailType":1,"ParticularType":52},
		"3":{"Name":"C","DetailType":1,"ParticularType":53}}
	var state := {"auto_config":config,"group_id":-1,"group_size":0,"nearby":{},
		"effects":[],"zones":{1:{4:20022}},"goods":[{1:8,2:1,9:1},{1:7,2:2,9:1},{1:9,2:3,9:1}],
		"gather_points":{4:{1:4,2:20016,4:50,5:0},5:{1:5,2:20016,4:0,5:70}}}
	assert(game.camp_support(state,0)=={"invite":[]} and game.quest_action(state,0)=={})
	game.skill_buttons.mode = game.skill_buttons.PK
	var wine:Dictionary = game.camp_support(state,0)
	assert(wine.wine==7 and wine.notice=="Tự dùng rượu - B")
	var order:Dictionary = game.quest_action(state,0)
	assert(order=={"collect":4} and game.camp.busy())
	var service = Session.new()
	var original = service.driver
	var sender = Sender.new()
	sender.active = true
	sender.role_id = 55
	service.driver = sender
	service.phase = "playing"
	service.perform("use_items",{"ids":[wine.wine]})
	service.perform("collect",order)
	assert(codec.decode("cs_spr_use_goods",body(sender,160))=={1:55,2:[7]})
	assert(body(sender,50041).get_string_from_utf8()=="4")
	assert(game.quest_action(state,1999)=={} and game.camp.busy())
	game.gathering.update({1:1,2:6.0,3:0.0,4:"Test"},0)
	assert(game.quest_action(state,2000)=={} and game.camp.visible)
	assert(game.camp_support(state,2000)=={"invite":[]})
	state.gather_points.erase(4)
	assert(game.quest_action(state,2400)=={} and game.camp.busy())
	assert(game.quest_action(state,3399)=={} and game.skill_buttons.mode==game.skill_buttons.PK)
	assert(game.quest_action(state,3400)=={} and game.skill_buttons.mode==game.skill_buttons.FARM)
	assert(not game.camp.busy() and not game.camp.ignored)
	game.gathering.update({1:2},0)
	state.goods.clear()
	assert(game.camp_support(state,3500).notice=="Không tìm thấy rượu!")
	assert(not game.camp_support(state,5500).has("notice"))
	# Hết rượu báo một lần, bật lại tự đánh thì báo lại; uống được rượu rồi hết thì cũng báo lại (#402).
	assert(not game.camp_support(state,8500).has("notice"))
	game.toggle_combat(game.skill_buttons.FARM)
	assert(game.camp_support(state,13500).notice=="Không tìm thấy rượu!")
	state.goods.append({1:7,2:2,9:1})
	assert(game.camp_support(state,18500).wine==7)
	state.goods.clear()
	assert(game.camp_support(state,23500).notice=="Không tìm thấy rượu!")
	game.reached = 97
	game.tasks.start(game.tasks.definitions,[{2:97,3:0}],[])
	game.objective = {"type":"monster","id":23}
	state.gather_points[5][5] = 35
	assert(game.quest_action(state,9000)=={"collect":5})
	game.gathering.update({1:1,2:6.0,3:0.0,4:"Test"},0)
	game.quest_action(state,9050)
	game.gathering.clear()
	game.quest_action(state,9150)
	assert(game.quest_action(state,10150)=={} and game.fighting_task())
	var camp = game.camp
	var points := {1:{1:1,2:20016,4:100,5:0}}
	var terrain := Terrain.new()
	assert(camp.tick(12000,true,true,false,Vector2.ZERO,points,terrain).walk==Vector2(55,0))
	assert(camp.tick(12500,true,true,false,Vector2(55,0),points,terrain)=={"collect":1})
	assert(camp.tick(13999,true,true,false,Vector2.ZERO,points,terrain)=={} and camp.busy())
	assert(camp.tick(14000,true,true,false,Vector2.ZERO,points,terrain)=={} and not camp.busy())
	# The ignored object survives a timeout, but a new object with its ID does not.
	assert(camp.choose(30000,Vector2.ZERO,points)==-1)
	points[1] = points[1].duplicate()
	assert(camp.choose(32000,Vector2.ZERO,points)==1)
	game.auto_target.remember(100,42,75)
	game.auto_target.path_failed(43,true)
	game.auto_target.path_failed(42,false)
	assert(game.auto_target.failed==-1)
	game.auto_target.path_failed(42,true)
	assert(game.auto_target.failed==42)
	game.auto_target.remember(500,43,25)
	assert(game.auto_target.failed==-1 and game.auto_target.hp==25 and game.auto_target.changed==500)
	state.hits = []
	state.camp = 1
	state.monsters = {42:{6:1,7:0,9:75,11:23,12:2,17:0},43:{6:3,7:0,9:25,11:23,12:2,17:0},
		44:{6:0,7:0,9:21,11:24,12:2,17:0}}
	game.hunt.assigned = 42
	game.casting.queue_quest(97,23,42,6)
	state.casts = [{"result":2}]
	assert(game.cast_step(state).has("warning"))
	assert(game.hunt.assigned==43 and game.casting.selected==43 and not game.casting.quest)
	game.reached = 0
	game.objective.clear()
	for code in [7,9]:
		game.auto_target.remember(900,44,21)
		state.casts = [{"result":code}]
		assert(game.cast_step(state).has("warning"))
		assert(game.auto_target.last==42 and game.casting.selected==42 and game.auto_target.hp==75)
	state.casts = [{"result":3}]
	assert(game.cast_step(state).has("warning") and game.casting.selected==42)
	game.free()
	original.free()
	service.free()
	sender.free()
	print("PASS fire camp packets, walking, progress, timeout, restart, wine and chase failure")
