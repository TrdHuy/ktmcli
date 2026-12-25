extends SceneTree

const Field = preload("res://src/game/field.gd")

func _init():
	call_deferred("verify")

func start(game,units:Array):
	game.interrupt_activity()
	game.hero = Vector2(100,100)
	game.stage.sprites.crowd.units = units
	game.objective = {"id":42,"type":"npc","pickup":true}
	game.markers = {"npc":[[42,"Marker",100,100]]}
	game.approach_objective(42)

func advance(game):
	game.hero = game.motion.advance(game.terrain,game.hero,Vector2.ZERO,10,0,2)

func check_approach():
	# Rounding on the near side of x=360 changes which terrain cell is tested.
	var hero := Vector2(100,100)
	var npc := preload("res://src/game/quest_resident.gd").new()
	var point := Vector2(379,699)
	var row := [8,42,"Guide",379,699,0,false]
	assert(npc.lookup([row],42,hero,1,true,0).goal==Vector2(359,658))
	var terrain := preload("res://src/game/world/ground.gd").new()
	terrain.grid.side = 64
	terrain.grid.extent = Vector2i(64,64)
	terrain.grid.mask.resize(64*64)
	terrain.grid.mask.fill(1)
	terrain.grid.mask[18*64+32] = 0
	var loot := preload("res://src/game/loot.gd").new()
	var drop := {2:1,3:379,4:699}
	assert(loot.order(drop,hero,terrain).walk==Vector2(359,658))
	var gather := preload("res://src/game/gathering.gd").new()
	var plants := {1:{1:1,2:42,4:379,5:699}}
	assert(gather.tick(100,42,hero,plants,false,terrain).is_empty())
	assert(gather.tick(600,42,hero,plants,false,terrain).walk==Vector2(359,658))
	assert(preload("res://src/game/shop.gd").approach(hero,point,terrain).walk==Vector2(359,658))
	terrain.grid.mask[17*64+32] = 0
	assert(loot.order(drop,hero,terrain).walk==point)
	terrain.free()
	print("PASS same approach cell for NPCs, loot and stalls, fallback on blocked cell")

func verify():
	check_approach()
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.terrain.grid.side = 32
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	var near := [4,42,"Near",220,100,0,false]
	var far := [5,42,"Far",270,100,0,false]
	var duplicate := [6,42,"Other",176,100,0,false]
	start(game,[])
	assert(game.arrival(0).is_empty())
	game.stage.sprites.crowd.units = [[1,42,"Monster",108,100,0,true],
		[2,42,"Gather",112,100,0,false,1],[3,99,"Other",126,100,0,false],far,near]
	assert(game.arrival(90).is_empty())
	var route:Dictionary = game.arrival(100)
	assert(route.has("path") and route.target==Vector2i(175,100))
	assert(game.ground.target_until==200 and game.sprite_index.marked==game.sprite_index.NPC_BASE+4)
	assert(game.arrival(120).is_empty())
	advance(game)
	game.stage.sprites.crowd.units.append(duplicate)
	assert(game.arrival(1000)=={"npc":4})
	assert(game.arrival(1010).is_empty())
	assert(game.stage.sprites.crowd.watching.has(4))
	for change in ["removed","new_scene","redirect","manual","busy","stall"]:
		start(game,[near])
		assert(game.arrival(100).has("path"))
		advance(game)
		match change:
			"removed": game.stage.sprites.crowd.units = [duplicate]
			"new_scene": game.stage.sprites.crowd.generation += 1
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
	game.terrain.grid.mask[8*32+5] = 0
	assert(game.arrival(100).target==Vector2i(220,100))
	game.terrain.grid.mask.fill(1)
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
