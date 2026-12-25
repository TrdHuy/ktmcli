extends SceneTree

const Codec = preload("res://src/infra/network/driver/proto.gd")
const Wire = preload("res://src/infra/network/driver/wire.gd")

class Driver extends "res://src/infra/network/driver/session.gd":
	var sent := []
	func write_frame(packet:PackedByteArray) -> Error:
		var raw := packet.duplicate()
		preload("res://tests/social_wire.gd").mask_range(raw,0,raw.size(),Wire.MASK)
		assert(raw.decode_u32(0)==raw.size()-4)
		sent.append([raw.decode_u16(4),raw.slice(11)])
		return OK

class Services extends Node:
	var session = preload("res://src/infra/network/session.gd").new()
	func _ready():
		add_child(session)
		session.driver = Driver.new()
		session.add_child(session.driver)
		session.driver.role_id = 7
		session.driver.active = true
		session.phase = "playing"
	func preview(_id:int) -> Texture2D:
		return ImageTexture.create_from_image(Image.create(320,320,false,Image.FORMAT_RGBA8))
	func perform(op:String,data:Dictionary):
		await session.perform(op,data)

class Scene extends "res://app/main.gd":
	func _ready():
		add_child(infra)
		infra = Services.new()
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		flow.observe({"phase":"playing","role":7})
		game.alive = true
		game.online = true
	func _process(_delta:float):
		pass

func _initialize():
	verify.call_deferred()

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.infra.session.driver
	var game = scene.game
	var terrain = game.terrain
	terrain.side = 32
	terrain.extent = Vector2i(32,32)
	terrain.mask.resize(1024)
	terrain.mask.fill(1)
	terrain.zones.resize(1024)
	check_lines(terrain)
	var info := {"Name":"Field","Width":640,"Height":640,"ShowMiniMap":false}
	game.tables = {"maps":{"1":info,"2":{"Name":"Village"}},"colonies":{},"atlas":{},"cross":{}}
	game.map_id = 1
	game.hero = Vector2(100,100)
	game.markers = {"npc":[[3,"Guide",100,100]],"portal":[[1,"Next",360,300,2,5,110,100,20]],"zone":[[0,"Hill",200,60]]}
	game.inventory.entries = [{2:72,3:10}]
	var panel = scene.ui.local_map
	panel.layout(Vector2(1280,720))
	await scene.open_local_map()
	assert(not panel.visible and game.local_map().warning.contains("không được"))
	info.ShowMiniMap = true
	game.posture.flying = true
	await scene.open_local_map()
	assert(panel.visible and panel.labels.size()==3 and panel.map_id==1 and panel.title.text=="Field (5,5)")
	panel._process(0)
	await scene.handle(panel.events.pop_front())
	assert(driver.sent.pop_front()==[50150,PackedByteArray()])
	panel.x_input.text = "18"
	panel.y_input.text = "15"
	panel.submit()
	var request:Dictionary = panel.events.pop_front()
	assert(request.position==Vector2(360,300))
	await scene.handle(request)
	game.posture.flying = false
	game.skill_timing.action_end = Time.get_ticks_msec()+1000
	await scene.handle(request)
	assert(driver.sent.is_empty() and not game.motion.path)
	game.skill_timing.action_end = -1
	game.loot.selling = true
	await scene.handle(request)
	assert(panel.info.text.contains("bán hàng") and driver.sent.is_empty())
	game.loot.selling = false
	await scene.handle(request)
	assert(driver.sent.size()==2 and driver.sent[0][0]==50046 and driver.sent[1][0]==107)
	var move:Dictionary = Codec.decode("sprite_move_data",driver.sent[1][1],[1])
	assert(move[1]==7 and move[4]==360 and move[5]==300 and move[6].ends_with("360_300"))
	assert(panel.visible and game.motion.navigating)
	driver.sent.clear()
	game.motion.cancel()
	game.conditions.active[6] = 1
	assert(game.navigate_map(2).warning.contains("khống chế"))
	game.conditions.active.clear()
	await scene.handle({"op":"world_travel","destination":1,"npc":3})
	assert(panel.visible and game.seeking==3)
	game.sprites.crowd.units = [[12,3,"Near",105,100,0,false],[18,3,"Far",200,100,0,false]]
	assert(game.arrival(0)=={"npc":12})
	await scene.handle({"op":"territories"})
	assert(scene.ui.query_progress.waiting==50123)
	assert(driver.sent.pop_front()==[50123,PackedByteArray()])
	var row := Codec.encode("guild_war_mini_map",{1:65,2:"Guild",3:1,4:"#abcdef",5:2,6:3})
	var payload := PackedByteArray([10,row.size()])
	payload.append_array(row)
	driver.receive_owners(payload)
	assert(driver.owners.size()==1 and driver.owners[0][2]=="Guild")
	scene.ui.query_progress.finish(50123)
	assert(not scene.ui.query_progress.visible)
	game.travel = preload("res://src/game/world/travel.gd").new({"items":{},"common":[[1,2,360,300,110,100,100]]})
	await scene.handle({"op":"world_travel","destination":2})
	assert(not panel.visible and game.trip.path==[1,2])
	assert(scene.ui.chat.preview.text=="Tự tìm đường: [Field] -> [Village]")
	driver.sent.clear()
	check_quick_items(scene,driver)
	scene.free()
	print("PASS map actions, guarded coordinate travel, contact, territory, radar items, line limits")
	quit()

func check_lines(terrain):
	assert(terrain.walkable(Vector2(0,0)) and not terrain.walkable(Vector2(620,200)))
	terrain.zones[32+1] = 1
	assert(terrain.has_path(Vector2.ZERO,Vector2(20,20)))
	terrain.zones[32+1] = 2
	assert(not terrain.has_path(Vector2.ZERO,Vector2(20,20)))
	var cells:Array[Vector2i] = []
	assert(terrain.bresenham(cells,Vector2i(3,5),Vector2i(1,1)))
	assert(cells.front()==Vector2i(3,5) and cells.back()==Vector2i(1,1))
	terrain.mask[3*32+3] = 0
	assert(not terrain.bresenham(cells,Vector2i(5,5),Vector2i(1,1)))
	assert(cells==[Vector2i(5,5),Vector2i(4,4)])
	assert(terrain.linear_point(Vector2(106,105),Vector2(21,20))==Vector2(80,80))
	assert(terrain.linear_point(Vector2(106,105),Vector2(104,102))==Vector2(106,105))
	assert(terrain.nearby(Vector2i(3,3))==Vector2i(4,4))
	terrain.zones.fill(0)
	terrain.mask.fill(1)

func check_quick_items(scene,driver):
	var items := {"42":{"IsMedicine":true}}
	var data := {"auto_config":driver.preferences.defaults(),"goods":[{1:99,2:42,9:4}],"local_id":7}
	var quick = scene.quick_items
	quick.tick(data,items,{},true,[{"slot":1,"select":42}],100)
	assert(not quick.tick(data,items,{},true,[],5099).has("save"))
	var saved:Dictionary = quick.tick(data,items,{},true,[],5100)
	assert(saved.save[4][1]==42)
	scene.infra.perform("save_auto",{"values":saved.save})
	assert(driver.sent.size()==1 and driver.sent.pop_front()[0]==50015)
	var use := [{"slot":1,"hold":false}]
	assert(quick.tick(data,items,{},false,use,5200).warning.contains("khống chế"))
	var action:Dictionary = quick.tick(data,items,{},true,use,5300)
	scene.infra.perform("use_items",{"ids":[action.use]})
	var sent:Array = driver.sent.pop_front()
	assert(sent[0]==160)
	var item:Dictionary = Codec.decode("cs_spr_use_goods",sent[1],[1])
	assert(item[1]==7 and item[2]==[99])
