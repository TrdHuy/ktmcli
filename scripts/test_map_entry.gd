extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	var gate := preload("res://src/game/entry_gate.gd").new()
	var stage := preload("res://src/game/stage/stage.gd").new()
	var sprites = stage.sprites
	var parent := Node2D.new()
	root.add_child(parent)
	parent.add_child(stage)
	var prefs := [0,0,0,0,0,0,0,0]
	sprites.state = {"display":prefs,"outfit":[],"action":"idle","fraction":0.0,"facing":0,
		"viewport":Rect2(0,0,100,100),"elapsed":0.0}
	var mob := {"actor":[5,2,true],"key":"2/0/normalstand1","hostile":true,"portal":false,"pos":Vector2(30,30),"phase":0.0}
	var monsters := {5:{9:1}}
	gate.begin(0)
	assert(not gate.visible_frames(350,stage,monsters))
	sprites.clips.idle = {"count":1,"poses":[[[0,0,8,8,0,0]]]}
	var image := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	sprites.state.outfit = [[0,image,[0,0,8,8,0,0],7]]
	assert(not gate.visible_frames(350,stage,{}))
	sprites.state.outfit.append([1,null,[0,0,8,8,0,0],5])
	assert(not gate.visible_frames(350,stage,{}) and gate.blocker=="leader_sprite")
	sprites.state.outfit[1][1] = image
	assert(gate.visible_frames(350,stage,{}))
	stage.hide()
	assert(not gate.visible_frames(350,stage,{}) and gate.blocker=="renderer")
	stage.show()
	parent.hide()
	assert(not gate.visible_frames(350,stage,{}))
	parent.show()
	assert(gate.visible_frames(350,stage,{}))
	parent.remove_child(stage)
	assert(not gate.visible_frames(350,stage,{}))
	parent.add_child(stage)
	sprites.state.outfit = []
	sprites.textures.idle = image
	sprites.state.facing = 2
	assert(not gate.visible_frames(350,stage,{}))
	sprites.state.facing = 0
	assert(not gate.visible_frames(349,stage,monsters))
	sprites.state.origin = Vector2(-100,200)
	var queued := {1:5,6:120,7:170,9:10}
	assert(not gate.visible_frames(350,stage,{},[queued]))
	assert(gate.blocker=="monster_sprite")
	assert(gate.visible_frames(350,stage,{},[{}, {6:101,7:101,9:0}, {6:120,7:50,9:10}]))
	prefs[7] = 1
	assert(gate.visible_frames(350,stage,{},[queued]))
	prefs[7] = 0
	# The viewport includes both limits, even before the actor is inserted.
	for edge in [Vector2(0,0),Vector2(1,1),Vector2(99,50),Vector2(50,99),
			Vector2(100,50),Vector2(50,100),Vector2(100,100),
			Vector2(101,100),Vector2(100,101),Vector2(-1,50),Vector2(50,-1)]:
		var outside:bool = edge.x<0 or edge.y<0 or edge.x>100 or edge.y>100
		sprites.onscreen = []
		var row := {6:100+int(edge.x),7:200-int(edge.y),9:1}
		assert(gate.visible_frames(350,stage,{},[row])==outside)
		var at_edge := mob.duplicate()
		at_edge.pos = edge
		sprites.onscreen = [at_edge]
		assert(gate.visible_frames(350,stage,monsters)==outside)
	sprites.onscreen = [mob]
	assert(not gate.visible_frames(350,stage,monsters))
	sprites.crowd.unavailable[mob.key] = true
	assert(not gate.visible_frames(351,stage,monsters) and not sprites.crowd.unavailable.has(mob.key))
	sprites.crowd.clips[mob.key] = {"frames":[[0,0,8,8,0,0]],"image":null}
	assert(not gate.visible_frames(352,stage,monsters))
	sprites.crowd.clips[mob.key].image = image
	assert(gate.visible_frames(352,stage,monsters))
	gate.cancel()
	assert(not gate.visible_frames(353,stage,monsters))
	sprites.crowd.previous[mob.actor] = mob.key
	var fresh := mob.duplicate()
	fresh.key = "waiting"
	assert(sprites.crowd.frame(fresh,0.0).image==image)
	sprites.crowd.respawn(5,2)
	assert(sprites.crowd.frame(fresh,0.0).is_empty())
	sprites.crowd.reset(false,{})
	assert(sprites.crowd.frame(mob,0.0).is_empty())
	for reason in ["dead","outside","hidden","npc","portal"]:
		monsters[5][9] = 0 if reason=="dead" else 1
		mob.pos.x = 110 if reason=="outside" else 30
		prefs[7] = int(reason=="hidden")
		mob.hostile = reason!="npc"
		mob.portal = reason=="portal"
		gate.begin(0)
		assert(gate.visible_frames(350,stage,monsters))
	sprites.textures.clear()
	prefs[5] = 1
	gate.begin(0)
	gate.cancel()
	assert(not gate.visible_frames(400,stage,monsters))
	gate.begin(400)
	assert(not gate.visible_frames(749,stage,monsters) and gate.visible_frames(750,stage,monsters))
	parent.free()
	check_new_scene(gate)
	check_travel(gate)
	print("PASS map entry, first visible frame, hidden actors, retry and cancelled transition")
	quit()

func check_travel(gate):
	const Motion = preload("res://src/game/motion.gd")
	var hero := Vector2(40,40)
	var points := [hero,hero,Vector2(60.9,40),Vector2(80,40),hero,Vector2(40,80)]
	assert(Motion.entry_headings(points,hero)==[6,2])
	var trip = preload("res://src/game/world/itinerary.gd").new()
	var graph = preload("res://src/game/world/travel.gd").new({"items":{},"common":[[1,2,120,40,0,0,100],[2,3,-1,-1,0,0,1]]})
	var terrain = preload("res://src/game/world/terrain.gd").new()
	terrain.side = 10
	terrain.extent = Vector2i(10,10)
	terrain.mask.resize(100)
	terrain.mask.fill(1)
	terrain.zones.resize(100)
	trip.path = [1,2,3]
	assert(trip.entry_path(graph,terrain,1,hero).back()==Vector2(120,40))
	assert(trip.entry_path(graph,terrain,2,hero).is_empty())
	assert(trip.entry_path(graph,terrain,3,hero).is_empty())
	assert(trip.entry_path(graph,terrain,1,Vector2(120,40)).is_empty())
	terrain.mask[22] = 0
	assert(trip.entry_path(graph,terrain,1,hero).is_empty())
	assert(trip.path==[1,2,3] and not trip.portal and trip.poll==0)
	terrain.free()
	var wardrobe = preload("res://src/game/wardrobe.gd").new()
	var skin := {"Armor":"a","Head":"b","Weapon":"c","Mantle":"","Rider":""}
	gate.begin(0)
	gate.directions = [6,2]
	assert(not gate.prepare(wardrobe,skin,true,true))
	var first:Dictionary = wardrobe.take()
	assert(first.direction==6 and first.action=="Walk")
	wardrobe.cache[first.key] = [[1]]
	wardrobe.pending = ""
	assert(not gate.prepare(wardrobe,skin,true,true))
	var second:Dictionary = wardrobe.take()
	assert(second.direction==2)
	wardrobe.complete(second,{})
	assert(gate.prepare(wardrobe,skin,true,true))
	gate.directions = [1]
	assert(not gate.prepare(wardrobe,skin,true,false))
	assert(wardrobe.take().action=="Run")
	gate.begin(2000)
	assert(not gate.directions and not gate.planned)

	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.map_id = 1
	game.hero = hero
	game.suit = skin
	game.trip.links = graph
	game.trip.itinerary = trip
	game.terrain.grid.side = 10
	game.terrain.grid.extent = Vector2i(10,10)
	game.terrain.grid.mask.resize(100)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(100)
	game.display[5] = 0
	game.display[7] = 0
	game.stage.sprites.state = {"display":game.display,"outfit":[[0,ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8)),[0,0,8,8,0,0],5]],"viewport":Rect2(0,0,100,100)}
	assert(not game.entry_ready(gate,2350,{}))
	var request:Dictionary = game.wardrobe.take()
	assert(request.direction==6 and request.action=="Run")
	game.wardrobe.cache[request.key] = [[1]]
	game.wardrobe.pending = ""
	game.stage.sprites.state.viewport = Rect2()
	assert(not game.entry_ready(gate,2360,{}))
	game.stage.sprites.state.viewport = Rect2(0,0,100,100)
	assert(game.entry_ready(gate,2370,{}) and gate.started<0)
	assert(not game.entry_ready(gate,2380,{}) and game.motion.path.is_empty())
	game.free()

func check_new_scene(gate):
	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	var stage = game.stage
	var sprites = stage.sprites
	var sheet := ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	var prior := {"display":game.display,"outfit":[],"players":[],"elapsed":0.0,"viewport":Rect2(0,0,100,100)}
	for layer in [5,6,7,0,1,8,9,16,12,13,14]:
		prior.outfit.append([layer,sheet,[0,0,2,2,0,0],layer])
	prior.players.append({"id":42,"parts":prior.outfit})
	var actor := [5,2,true]
	var old := {"actor":actor,"key":"2/0/normalstand1","pos":Vector2(10,10),"phase":0.0,"hostile":true,"portal":false}
	sprites.onscreen = [old]
	sprites.crowd.clips[old.key] = {"frames":[[0,0,2,2,0,0]],"image":sheet}
	sprites.render(prior)
	gate.begin(0)
	assert(gate.visible_frames(350,stage,{5:{9:1}}))
	game.session({"phase":"loading_region"})
	gate.begin(400)
	assert(not gate.visible_frames(750,stage,{}))
	assert(not sprites.state and not sprites.onscreen and not sprites.crowd.frame(old,0.0))
	assert(prior.outfit.size()==11 and prior.players.size()==1)
	sprites.render({"display":game.display,"outfit":[prior.outfit[0]],"viewport":prior.viewport})
	assert(gate.visible_frames(750,stage,{}))
	game.free()
	print("PASS scene transition invalidates all prior role layers and monster frames before the next submission")
