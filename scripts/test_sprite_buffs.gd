extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Codec = preload("res://infra/network/driver/proto.gd")
const Wire = preload("res://tests/social_wire.gd")
const Magic = preload("res://game/actors/magic.gd")
const Field = preload("res://game/field.gd")

func _initialize():
	verify.call_deferred()

func verify():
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
