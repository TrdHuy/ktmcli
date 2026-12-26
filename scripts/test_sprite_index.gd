extends SceneTree

const Field = preload("res://src/game/field.gd")
const Driver = preload("res://src/infra/network/driver.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const BASE := 0x7F000000

func _init():
	call_deferred("verify")

func verify():
	check_turns()
	var game = Field.new()
	root.add_child(game)
	var driver = Driver.new()
	for id in [5,6,7]:
		driver.population.receive(408,Codec.encode("npcrole",{1:id,2:42 if id!=7 else 55,5:150,6:120}),1)
	driver.character[29] = [{1:42,2:1},{1:42,2:5},{1:55,2:0}]
	var data := {"monsters":{},"residents":driver.population.residents,"npc_states":driver.character[29],
		"population":driver.population.drain(),"steering":[],"rate":21}
	game.creature_step(data,0.1)
	assert(game.magic.auras.size()==2)
	assert(game.magic.auras.has(Vector2i(BASE+5,11)) and game.magic.auras.has(Vector2i(BASE+6,11)))
	assert(game.sprite_index.by_resource(42)==[BASE+5,BASE+6])
	assert(game.magic_points()[BASE+5]==Vector2(150,120))
	var crowd = game.stage.sprites.crowd
	crowd.live = true
	crowd.replace(data.population)
	game.resident_opacity.replace(data.population.units,Time.get_ticks_msec())
	for id in [5,6,7]:
		var actor := [id,42 if id!=7 else 55,false]
		crowd.watch(id,Vector2(200,120),0)
		crowd.previous[actor] = "old"
		crowd.players[actor] = crowd.Player.new()
	game.sprite_index.select_npc(5)
	game.resident_opacity.active[5].opacity.alpha = 0.5
	assert(game.effect_opacity()[BASE+5]==0.5)
	var job:Dictionary = game.magic.take()
	assert(job.id==11 and job.phase=="Aura")
	game.magic.complete(job,{"frames":[Rect2i(0,0,2,2)],"image":null,"ground":false,"loop":true})
	var drawn:Array = game.magic.overlays(game.magic_points(),false,0.2,false,game.effect_opacity())
	assert(drawn.size()==2 and drawn[0].point==Vector2(150,120) and drawn[0].tint.a==0.5)
	data.population = {}
	game.magic.auras[Vector2i(BASE+5,11)].age = 0.3
	game.creature_step(data,0.1)
	assert(game.magic.auras[Vector2i(BASE+5,11)].age==0.3)
	driver.population.receive(409,"6:2".to_utf8_buffer(),1)
	driver.population.receive(409,"7:1".to_utf8_buffer(),1)
	driver.population.receive(408,Codec.encode("npcrole",{1:7,2:55,5:150,6:120}),1)
	driver.population.receive(409,"5:1".to_utf8_buffer(),1)
	driver.population.receive(408,Codec.encode("npcrole",{1:5,2:42,5:160,6:140}),1)
	data.population = driver.population.drain()
	game.creature_step(data,0.1)
	crowd.replace(data.population)
	game.resident_opacity.replace(data.population.units,Time.get_ticks_msec())
	assert(crowd.watching.keys()==[6] and game.sprite_index.marked==0)
	assert(crowd.players.keys()==[[6,42,false]] and crowd.previous.keys()==[[6,42,false]])
	assert(game.resident_opacity.active[5].opacity.alpha==1.0)
	assert(game.magic.auras[Vector2i(BASE+5,11)].age==0.0)
	assert(game.magic.auras[Vector2i(BASE+6,11)].age>0.0)
	assert(game.magic_points()[BASE+5]==Vector2(160,140))
	for state in range(2,7):
		driver.update_npc_states(153,("42:%d"%state).to_utf8_buffer())
		game.creature_step(data,0.1)
		var effect:int = [0,11,12,67,68,56,57][state]
		assert(game.magic.auras.size()==2 and game.magic.auras.has(Vector2i(BASE+5,effect)))
	driver.population.receive(409,"5:1".to_utf8_buffer(),1)
	data.population = driver.population.drain()
	game.creature_step(data,0.1)
	assert(not game.magic_points().has(BASE+5) and game.sprite_index.by_resource(42)==[BASE+6])
	assert(game.magic.auras.size()==1)
	driver.update_npc_states(153,"42:0".to_utf8_buffer())
	game.creature_step(data,0.1)
	assert(game.magic.auras.is_empty())
	driver.update_npc_states(153,"42:1".to_utf8_buffer())
	data.rate = 20
	game.creature_step(data,0.1)
	assert(game.magic.auras.is_empty())
	# A slow entry frame must not consume the only quest update.
	data.rate = 21
	game.creature_step(data,0.1)
	assert(game.magic.auras.has(Vector2i(BASE+6,11)))
	var attached:Dictionary = game.magic.auras[Vector2i(BASE+6,11)]
	game.creature_step(data,0.1)
	assert(is_same(attached,game.magic.auras[Vector2i(BASE+6,11)]))
	data.rate = 20
	driver.update_npc_states(153,"42:2".to_utf8_buffer())
	game.creature_step(data,0.1)
	assert(game.magic.auras.is_empty())
	driver.update_npc_states(153,"42:0".to_utf8_buffer())
	game.creature_step(data,0.1)
	data.rate = 21
	game.creature_step(data,0.1)
	assert(game.magic.auras.is_empty())
	var spawn := {"peer":6,"spawn":Vector2(40,40),"direction":0,"speed":1,"sex":0,"hp":1,"name":"A"}
	game.update_player(spawn)
	game.relations.target = 6
	game.casting.selected = 6
	game.casting.chasing = 4
	game.magic.decorate(6,72,21)
	game.hits.pending[6] = [1]
	game.hits.last[6] = 10
	var walk = game.players[6].motion
	walk.path = [Vector2(50,50)]
	game.update_player({"peer":6,"leave":true})
	assert(not game.relations.target and game.casting.selected==-1 and game.casting.chasing==-1)
	assert(walk.path.is_empty() and game.hits.pending.is_empty() and game.hits.last.is_empty())
	assert(game.magic.auras.is_empty() and game.magic_points().has(BASE+6))
	game.update_player(spawn)
	game.magic.decorate(6,72,21)
	game.update_player(spawn)
	assert(game.magic.auras.is_empty())
	game.session({"phase":"loading_region"})
	assert(game.players.is_empty() and game.sprite_index.by_resource(42).is_empty())
	assert(game.magic_points().is_empty())
	driver.population.clear()
	check_live_marks(game,driver)
	preload("res://tests/monster_rank.gd").run(game,driver,Codec)
	driver.free()
	game.free()
	print("PASS sprite index")
	quit()

func check_live_marks(game,driver):
	const Radar = preload("res://src/game/radar.gd")
	var pop = driver.population
	driver.character[29] = []
	var npc := Codec.encode("npcrole",{1:7,2:42,5:150,6:120})
	pop.receive(408,npc,1)
	pop.receive(408,Codec.encode("npcrole",{1:8,2:42,5:160,6:120}),1)
	pop.receive(122,Codec.encode("monster_data",{1:7,11:42,9:80,6:100,7:110}),1)
	pop.stage.advance(5)
	pop.receive(50039,Codec.encode("grow_point_object",{1:7,2:42,4:130,5:140}),1)
	pop.receive(50050,Codec.encode("dynamic_area",{1:7,2:100,3:100,4:42}),1)
	pop.advance_objects(5)
	var snapshot := {"residents":pop.residents,"steering":[],"rate":21,"npc_states":driver.character[29],
		"population":pop.drain(),"monsters":{}}
	game.creature_step(snapshot,0.0)
	var state := {"hero":Vector2.ZERO,"focus":Vector2.ONE,"trial":{"actors":0},"players":[]}
	var session := {"phase":"playing","npc_states":driver.character[29],"monsters":pop.stage.live,
		"gather_points":pop.points,"zones":pop.zones,"residents":pop.residents,"nearby":{},"bot_headers":{}}
	# A single state can arrive for a resource absent from the saved list.
	driver.update_npc_states(153,"42:2".to_utf8_buffer())
	assert(driver.character[29].is_empty())
	var display:Dictionary = Radar.project(state,session,[],true,false)
	for key in ["n7","n8","m7","g7","z7"]:
		assert(display.tasks.get(key)==2)
	# Only real NPCs get the world effect. Scene-only marks must not
	# migrate to another sprite that reuses its ID and template.
	snapshot.population = {}
	snapshot.npc_revision = pop.npc_revision
	game.creature_step(snapshot,0.0)
	assert(game.sprite_index.marks=={BASE+7:12,BASE+8:12})
	pop.receive(409,"7:1".to_utf8_buffer(),1)
	pop.receive(408,npc,1)
	snapshot.population = pop.drain()
	game.creature_step(snapshot,0.0)
	assert(game.sprite_index.marks=={BASE+8:12})
	var item := Codec.encode("npctask_state",{1:42,2:4})
	var earlier := Codec.encode("npctask_state",{1:42,2:1})
	driver.update_npc_states(154,PackedByteArray([10,earlier.size()])+earlier+PackedByteArray([10,item.size()])+item)
	session.npc_states = driver.character[29]
	assert(session.npc_states[0][2]==4)
	display = Radar.project(state,session,[],true,false)
	assert(display.tasks.n7==4 and display.tasks.n8==4 and display.tasks.g7==4)
	driver.update_npc_states(153,"42:0".to_utf8_buffer())
	display = Radar.project(state,session,[],true,false)
	assert(not display.tasks.n7 and not display.tasks.g7 and not display.tasks.m7 and not display.tasks.has("z7"))
	game.session({"phase":"loading_region"})
	pop.clear()
	print("PASS NPC state broadcasts by resource, map-only icons on non-NPCs and reused IDs")

func check_turns():
	var actors := preload("res://src/game/stage/crowd.gd").new()
	actors.reset(true,{})
	actors.replace({"units":[[15,42,"",0,0,5,false],[22,41,"",20,0,2,false]]})
	var area := Rect2(-100,-100,200,200)
	actors.watch(15,Vector2.RIGHT,0)
	actors.watch(22,Vector2(20,50),200,0.2)
	assert(actors.watching[15].direction==6 and actors.watching[22].direction==4)
	actors.orient(Vector2.LEFT,200)
	assert(actors.watching[15].direction==2)
	actors.turn_for(15,3,201,250)
	actors.orient(Vector2.RIGHT,450)
	assert(not actors.watching.has(22) and actors.visible(area,Vector2.ZERO)[0].key=="42/3/normalstand1")
	actors.units[0][5] = 1
	actors.orient(Vector2.RIGHT,451)
	assert(not actors.watching and actors.visible(area,Vector2.ZERO)[0].key=="42/1/normalstand1")
	actors.turn_for(15,5,500,100)
	actors.watch(15,Vector2.LEFT,550)
	actors.orient(Vector2.UP,600)
	assert(actors.watching[15].direction==2)
	actors.retire_npc(15,42)
	assert(not actors.watching)
	print("PASS NPC timer replacement, independent turns, updated base heading and release")
