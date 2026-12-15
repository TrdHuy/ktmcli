extends SceneTree

const Field = preload("res://game/field.gd")

func _init():
	call_deferred("verify")

func start(game,units:Array):
	game.interrupt_activity()
	game.hero = Vector2(100,100)
	game.sprites.crowd.units = units
	game.objective = {"id":42,"type":"npc","pickup":true}
	game.markers = {"npc":[[42,"Marker",100,100]]}
	game.approach_objective(42)

func advance(game):
	game.hero = game.motion.advance(game.terrain,game.hero,Vector2.ZERO,10,0,2)

func verify():
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.terrain.side = 32
	game.terrain.extent = Vector2i(32,32)
	game.terrain.mask.resize(1024)
	game.terrain.mask.fill(1)
	game.terrain.zones.resize(1024)
	var near := [4,42,"Near",220,100,0,false]
	var far := [5,42,"Far",270,100,0,false]
	var duplicate := [6,42,"Other",176,100,0,false]
	start(game,[])
	assert(game.arrival(0).is_empty())
	game.sprites.crowd.units = [[1,42,"Monster",108,100,0,true],
		[2,42,"Gather",112,100,0,false,1],[3,99,"Other",126,100,0,false],far,near]
	assert(game.arrival(90).is_empty())
	var route:Dictionary = game.arrival(100)
	assert(route.has("path") and route.target==Vector2i(175,100))
	assert(game.ground.target_until==200 and game.sprite_index.marked==game.sprite_index.NPC_BASE+4)
	assert(game.arrival(120).is_empty())
	advance(game)
	game.sprites.crowd.units.append(duplicate)
	assert(game.arrival(1000)=={"npc":4})
	assert(game.arrival(1010).is_empty())
	assert(game.sprites.crowd.watching.has(4))
	for change in ["removed","new_scene","redirect","manual","busy","stall"]:
		start(game,[near])
		assert(game.arrival(100).has("path"))
		advance(game)
		match change:
			"removed": game.sprites.crowd.units = [duplicate]
			"new_scene": game.sprites.crowd.generation += 1
			"redirect": game.hero = Vector2(172,100)
			"manual": game.pad.intent = Vector2.RIGHT
			"busy": game.casting.waiting = true
		var result:Dictionary = game.arrival(500,change=="stall")
		assert(result.has("warning") if change=="stall" else result.is_empty())
		assert(not game.seeking)
		if change=="busy":
			game.interrupt_activity()
			assert(game.casting.waiting)
			game.casting.resolve(0)
	start(game,[near])
	game.terrain.mask[8*32+5] = 0
	assert(game.arrival(100).target==Vector2i(220,100))
	game.terrain.mask.fill(1)
	start(game,[])
	assert(game.arrival(500).is_empty())
	assert(game.arrival(3500).has("warning"))
	assert(game.arrival(3600).is_empty())
	start(game,[])
	game.objective.pickup = false
	assert(game.arrival(500).has("warning"))
	start(game,[[15,42,"A",150,100,0,false],[16,42,"B",100,150,0,false]])
	assert(game.arrival(0)=={"npc":15})
	game.free()
	print("PASS quest resident")
	quit()
