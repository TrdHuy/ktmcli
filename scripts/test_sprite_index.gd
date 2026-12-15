extends SceneTree

const Field = preload("res://game/field.gd")
const Driver = preload("res://infra/network/driver/session.gd")
const Codec = preload("res://infra/network/driver/proto.gd")
const BASE := 0x7F000000

func _init():
	call_deferred("verify")

func verify():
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
	game.sprites.crowd.residents.replace(data.population.units,0)
	game.sprites.crowd.residents.active[5].opacity.alpha = 0.5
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
	driver.population.receive(409,"5:1".to_utf8_buffer(),1)
	driver.population.receive(408,Codec.encode("npcrole",{1:5,2:42,5:160,6:140}),1)
	data.population = driver.population.drain()
	game.creature_step(data,0.1)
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
	preload("res://tests/monster_rank.gd").run(game,driver,Codec)
	driver.free()
	game.free()
	print("PASS sprite index")
	quit()
