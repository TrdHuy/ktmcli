extends RefCounted

static func run(root,Field,Identity):
	var game = Field.new()
	root.add_child(game)
	var identity = Identity.new()
	var local := {1:9,62:1}
	var nearby := {12:{1:12,62:2}}
	var session := {"local_id":9,"role_extra":local,"nearby":nearby,"bot_headers":{13:{62:1}},
		"rate":60,"hits":[],"casts":[]}
	game.tables = {"offices":[{"ID":1,"EffectID":334},{"ID":2,"EffectID":336}]}
	game.players = {12:{"point":Vector2.ONE},13:{"point":Vector2.ZERO}}
	var magic = game.magic
	var leader := Vector2i(9,334)
	var original := Vector2i(12,336)
	var replacement := Vector2i(12,334)
	game.receive_casts(session)
	assert(magic.auras.size()==3 and magic.auras[leader].time==-1.0)
	assert(magic.auras.has(original) and magic.auras.has(Vector2i(13,334)))
	while magic.pending:
		magic.complete(magic.take(),{"ground":true,"loop":true,"image":null,"frames":[0,1]})
	var layers:Array = magic.overlays(game.magic_points(),false,0.7)
	assert(layers.size()==3 and layers[1].ground)
	game.receive_casts(session)
	assert(magic.auras[original].age==0.7)
	identity.apply(50122,"12:1:2:3:4:2".to_utf8_buffer(),local,nearby,{})
	game.receive_casts(session)
	assert(magic.auras[original].age==0.7)
	identity.apply(50122,"12:1:2:3:4:1".to_utf8_buffer(),local,nearby,{})
	game.receive_casts(session)
	assert(not magic.auras.has(original) and magic.auras[replacement].age==0.0)
	assert(magic.auras[leader].age==0.7)
	game.release_actor(game.players,12)
	assert(not magic.auras.has(replacement))
	game.players[12] = {"point":Vector2.ONE}
	game.receive_casts(session)
	assert(magic.auras.has(replacement))
	identity.apply(50122,"9:1:2:3:4:0".to_utf8_buffer(),local,nearby,{})
	session.rate = 20
	nearby[12][62] = 2
	game.receive_casts(session)
	assert(not magic.auras.has(leader) and not magic.auras.has(original) and not magic.auras.has(replacement))
	assert(magic.auras.size()==1)
	game.free()
	print("PASS office effects, rank packets, shared resources, stable playback, release and actor reuse")

static func windows(role,row:Dictionary):
	var timing = role.skill_timing
	var factions := {"10":{"Subs":{"1":{"IsPhysical":true},"2":{"IsPhysical":false}}}}
	var index := 0
	for route in [-1,0,1,2]:
		var session := {"faction":-1 if route<0 else 10,"route":route,"attack_speed":int(row.speed),"cast_speed":100-int(row.speed)}
		timing.update(session,factions)
		# The first whole millisecond at which ktmcore allows the next skill.
		var edge := 0
		timing.independent = -1
		timing.regular = 10000
		while not timing.ready(10000+edge):
			edge += 1
		for age in [edge-1,edge]:
			for quick in [99,100]:
				for pending in [false,true]:
					timing.regular = 10000-age
					timing.independent = 10000-quick
					role.casting.waiting = pending
					assert(role.skill_finished(10000)==row.checks[index],str(session))
					index += 1
	assert(index==row.checks.size())

static func events(role,marks:Array,driver):
	var offices := [{"ID":1,"EffectID":334},{"ID":2,"EffectID":336}]
	var calls := []
	for rank in [1,2,99]:
		var changes:Array = role.offices.sync({"local_id":9,"role_extra":{62:rank}},{},offices)
		for event in changes:
			assert(event[1]==9 and (not event[7] or event[5]==-1))
			calls.append(event[3] if event[7] else -event[3])
	driver.advance_effect()
	driver.advance_effect(true)
	calls.append_array(driver.take_levels())
	assert(driver.take_levels().is_empty())
	driver.free()
	assert(calls==marks.map(func(value):return int(value)))
