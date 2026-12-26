extends RefCounted

static func run(root,Field,Spells):
	var game = Field.new()
	root.add_child(game)
	var magic = game.magic
	var clip := {"ground":true,"loop":true,"frames":[0,1],"image":null}
	var skill := {"CastEffectID":72,"StateEffectID":72}
	game.spells = Spells.new({"skills":{"1":skill}})
	var row := {1:20,6:1,7:2,8:0,9:100,11:9,13:100,14:[{1:1,2:100,3:1000}],17:1}
	var state := {"monsters":{20:row},"rate":60,"now":100,"steering":[],"local_id":7,
		"skill_events":[{1:20,3:1}],"casts":[],"hits":[]}
	var id := Vector2i(20,72)
	game.display[8] = 0
	game.creature_step(state,0)
	# The permanent elite mark is applied after the initial snapshot buff.
	assert(magic.auras[id].time==-1.0)
	game.receive_casts(state)
	magic.complete(magic.take(),clip)
	var points:Dictionary = game.magic_points()
	assert(magic.overlays(points,false,0.55)[0].rect==0)
	game.receive_casts(state)
	assert(not magic.auras[id].has("cast"))
	assert(magic.overlays(points,false,0.1)[0].rect==1)
	magic.aura({1:20,3:72,7:0},0,60)
	assert(not magic.auras)
	game.display[8] = 1
	game.receive_casts(state)
	assert(not magic.auras)
	game.display[8] = 0
	game.receive_casts(state)
	assert(magic.overlays(points,false,0.4)[0].ground)
	game.receive_casts(state)
	assert(not magic.overlays(points,false,0.1))
	assert(magic.overlays(points,false,0.5)[0].rect==0)
	assert(magic.overlays(points,false,0.5)[0].rect==1)
	assert(not magic.overlays(points,false,0.1) and not magic.auras)
	game.receive_casts(state)
	state.rate = 20
	game.receive_casts(state)
	assert(not magic.auras)
	state.rate = 60
	game.receive_casts(state)
	var crowd = game.stage.sprites.crowd
	var actor := [20,9,true]
	var npc := [20,9,false]
	var pool = crowd.clocks(actor)
	var free_before:int = pool.idle.size()
	var clock = pool.take()
	clock.cursor = 7
	crowd.players[actor] = clock
	crowd.previous[actor] = "9/0/attack1"
	crowd.previous[npc] = "9/0/normalstand1"
	state.population = {"inserted":20}
	row[14] = []
	row[17] = 0
	game.creature_step(state,0)
	assert(not magic.auras and not crowd.players.has(actor))
	assert(pool.idle.size()==free_before and is_same(pool.idle.back(),clock))
	assert(clock.cursor==0)
	assert(not crowd.previous.has(actor) and crowd.previous.has(npc))
	game.receive_casts(state)
	state.population = {}
	state.monsters.clear()
	game.creature_step(state,0)
	assert(not magic.auras)
	magic.clear()
	magic.aura({1:20,3:72,5:-1,7:1},0,60)
	magic.cast(20,skill,-1,60,false)
	clip.loop = false
	magic.complete(magic.take(),clip)
	assert(magic.overlays(points,true,1.0).size()==1 and magic.auras[id].cast)
	# A long first frame cannot skip the last sprite of the cast.
	assert(magic.overlays(points,true,0.1)[0].rect==1)
	assert(magic.overlays(points,true,0.4)[0].rect==1)
	assert(not magic.overlays(points,true,0.1))
	magic.clear()
	# Resource 65 is used for both a cast (1997/1998) and a status (332).
	# Keep a monster's one-shot override local to the playback instance.
	magic.cast(20,{"CastEffectID":65},-1,60,false)
	magic.aura({1:21,3:65,5:-1,7:1},0,60)
	var shared := {"ground":false,"loop":true,"image":null,"frames":[0,1]}
	magic.complete(magic.take(),shared)
	points[21] = Vector2(100,0)
	assert(magic.overlays(points,false,0.5).size()==2)
	assert(magic.overlays(points,false,0.5).size()==2)
	assert(magic.overlays(points,false,0.1).size()==1)
	assert(shared.loop and magic.auras.keys()==[Vector2i(21,65)])
	assert(magic.overlays(points,false,0.1)[0].rect==0)
	game.free()
	print("PASS shared status sprite keeps its loop after a monster cast")
	print("PASS monster spawn effects, duplicate cast, shared loop, quality, reuse and removal")
