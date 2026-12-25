extends SceneTree

const Driver = preload("res://src/infra/network/driver/session.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")
const Wire = preload("res://tests/social_wire.gd")
const Magic = preload("res://src/game/actors/magic.gd")
const Field = preload("res://src/game/field.gd")

func _initialize():
	verify.call_deferred()

func verify():
	check_residents()
	var d := Driver.new()
	d.role_id = 7
	d.active = true
	d.character = {1:7,36:[]}
	var m := Magic.new()
	var points := {7:Vector2.ZERO}
	var row := {1:7,2:12,3:99,4:1000,5:250,7:1}
	var id := Vector2i(7,99)
	d.ingest(Wire.frame(45015,Codec.encode("g2_c_sprite_buff",row)))
	assert(d.take_status().size()==1 and d.character[36].size()==1)
	m.aura(d.take_auras()[0],1000,60)
	m.overlays(points,false,0.125)
	assert(m.auras[id].time==0.125)
	row[7] = 0
	d.ingest(Wire.frame(45015,Codec.encode("g2_c_sprite_buff",row)))
	m.aura(d.take_auras()[0],1125,60)
	assert(not m.auras and not d.character[36])
	d.free()
	m.recover_buffs(7,[{1:12,2:1000,3:250}],{"12":{"StateEffectID":99}},1250,60)
	assert(not m.auras)
	m.recover_buffs(7,[{1:12,2:1000,3:-1}],{"12":{"StateEffectID":99}},1250,60)
	m.overlays(points,false,20.0)
	assert(m.auras[id].time==-1.0)
	row[7] = 1
	row[2] = 13
	m.aura(row,1000,60)
	assert(m.auras.size()==1 and m.auras[id].time==0.25)
	m.overlays(points,false,0.25)
	assert(not m.auras)
	check_dead_owners()
	print("PASS sprite buffs")
	quit()

func check_dead_owners():
	var game := Field.new()
	root.add_child(game)
	game.local_actor = 7
	game.alive = false
	var m = game.magic
	for actor in [7,8,9]:
		if actor!=7:
			game.players[actor] = {"conditions":game.conditions,"hp":int(actor==9),"point":Vector2.ONE}
		m.aura({1:actor,3:99,4:1000,5:250,7:1},1000,60)
	m.complete(m.take(),{"frames":[Rect2i(0,0,2,2)],"image":null,"ground":false,"loop":true})
	var points := game.magic_points()
	assert(game.effect_frames(points,false,0.25,false).size()==2)
	assert(m.auras.has(Vector2i(7,99)) and m.auras.has(Vector2i(8,99)))
	assert(game.effect_frames(points,false,1.0,false).size()==2)
	# Explicit removal still wins. Reviving processes elapsed wall time immediately.
	m.aura({1:7,3:99,7:0},2300,60)
	assert(game.effect_frames(points,false,0.1,false).size()==1)
	game.players[8].hp = 1
	assert(not game.effect_frames(points,false,0.0,false))
	assert(not m.auras)
	game.free()

func check_residents():
	const BASE := 0x7f000000
	var game := Field.new()
	root.add_child(game)
	var d := Driver.new()
	d.role_id = 7
	d.active = true
	d.character = {1:7,36:[]}
	var pop = d.population
	var spawn := Codec.encode("npcrole",{1:5,2:21,5:50,6:40})
	pop.receive(408,spawn,1)
	var data := {"local_id":7,"hits":[],"casts":[],"now":1000,"rate":60,"monsters":{},"residents":pop.residents,
		"npc_states":[{1:21,2:1}],"steering":[],"population":pop.drain()}
	game.creature_step(data,0)
	var row := {1:5,2:12,3:99,4:1000,5:-1,7:1}
	d.ingest(Wire.frame(45015,Codec.encode("g2_c_sprite_buff",row)))
	assert(not d.take_auras())
	row[1] = BASE+5
	var id := Vector2i(BASE+5,99)
	var marker := Vector2i(BASE+5,11)
	var packet := Wire.frame(45015,Codec.encode("g2_c_sprite_buff",row))
	d.ingest(packet)
	data.auras = d.take_auras()
	game.receive_casts(data)
	assert(game.magic.auras.has(id) and game.magic.auras.has(marker))
	# An old packet still in the batch cannot resurrect an aura on a reused ID.
	d.ingest(packet)
	pop.receive(409,"5:1".to_utf8_buffer(),1)
	pop.receive(408,spawn,1)
	game.hits.pending[BASE+5] = [1]
	game.hits.last[BASE+5] = 998
	row[3] = 80
	d.ingest(Wire.frame(45015,Codec.encode("g2_c_sprite_buff",row)))
	data.auras = d.take_auras()
	data.population = pop.drain()
	game.receive_casts(data)
	game.creature_step(data,0)
	assert(not game.magic.auras.has(id) and game.magic.auras.has(marker))
	assert(game.magic.auras.has(Vector2i(BASE+5,80)))
	assert(not game.hits.pending and not game.hits.last)
	pop.receive(409,"5:1".to_utf8_buffer(),1)
	data.population = pop.drain()
	data.auras = []
	game.creature_step(data,0)
	assert(not game.magic.auras)
	d.free()
	game.free()
	print("PASS NPC scene IDs, replacement and same-tick buffs")
