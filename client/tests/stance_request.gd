extends RefCounted

static func check(root,game,driver,codec,actions,transport):
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(92.7,71.9)
	game.motion.path = [Vector2(112,72)]
	game.motion.facing = 4
	game.casting.selected = 37
	var learned := [{2:10,3:2}]
	assert(actions.prepare(game,true,[{2:10,3:0}],false,false,false).has("warning"))
	assert(game.motion.path.size()==1)
	assert(actions.prepare(game,true,learned,false,false,false)=={"skill":10,"target":37,"direction":4,"point":Vector2i(92,71)})
	assert(game.motion.path.is_empty() and game.motion.packet.is_empty())
	assert(actions.prepare(game,true,learned,false,false,true).is_empty())
	game.riding = true
	assert(actions.prepare(game,false,[],true,false,false).is_empty())
	assert(actions.prepare(game,false,[],false,false,false).has("warning"))
	game.riding = false
	assert(actions.prepare(game,false,[],false,true,false).is_empty())
	var request:Dictionary = actions.prepare(game,false,[],false,false,false)
	var bytes:PackedByteArray = transport.sit(request.point,request.direction,63000000000123)
	assert(codec.decode("c2_g_sprite_change_action",bytes)=={1:4,2:92,3:71,4:8,5:63000000000123})
	driver.active = true
	driver.role_id = 9
	driver.peers[37] = {}
	for op in [50007,45020,50007,50007]:
		var body:PackedByteArray
		match driver.steering.size():
			0: body = codec.encode("g2_c_sprite_change_action",{1:9,2:4,3:92,4:71,5:8})
			1: body = codec.encode("g2_c_fly_to_position",{1:37,2:100,3:200,4:0.625,5:6})
			_: body = codec.encode("g2_c_sprite_change_action",{1:99,2:4,3:92,4:71,5:8})
		var frame := PackedByteArray()
		frame.resize(6)
		frame.encode_u32(0,body.size()+2)
		frame.encode_u16(4,op)
		frame.append_array(body)
		driver.ingest(frame)
	assert(driver.take_motion()==[{"posture":8,"direction":4,"point":Vector2(92,71)},{"peer":37,"flight":true,"direction":6,"duration":0.625,"point":Vector2(100,200)}])
	assert(transport.read(50007,PackedByteArray([14]),9,{}).is_empty())
	driver.free()
	game.free()
	print("PASS stance restrictions, seat request, local posture and remote flight")
