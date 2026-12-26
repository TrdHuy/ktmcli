extends RefCounted

static func run(root,transport,wire,field):
	var driver = transport.new()
	driver.map_id = 55
	driver.role_id = 9
	driver.active = true
	driver.character = driver.Proto.initial("role_data")
	driver.character[1] = 9
	var game = field.new()
	root.add_child(game)
	var person := {2:11,3:"Peer",8:40,9:50,10:4,11:100,12:110,14:10,31:2,
		13:[{1:5,2:21,3:-1,4:1}]}
	var bot := person.merged({2:12,3:"Bot",4:1},true)
	var first = wire.frame(110,driver.Proto.encode("role_data_mini",person))
	var second = wire.frame(50073,driver.Proto.encode("role_data_mini",bot))
	var gear = wire.frame(50134,driver.Proto.encode("role_data_mini",{2:11,15:71,16:66,17:3,26:1}))
	driver.ingest(first+second+gear)
	for i in range(1,5):
		driver.advance_people(i)
	assert(driver.peers.has(11) and driver.bots.has(12) and not driver.frames and not driver.steering)
	driver.advance_people(5)
	driver.advance_people(5)
	assert(wire.sent(driver)==[211,"9:11"] and wire.sent(driver)==[211,"9:12"] and not driver.frames)
	var events:Array = driver.take_motion()
	assert(events.size()==4 and events[0].buffs[0][1]==5 and events[2].buffs[0][1]==5)
	assert(events[1].gear.slice(0,2)==[71,66] and events[1].forge==3 and events[1].series==1)
	game.apply_motion(events)
	assert(game.players[11].male and not game.players[12].male and game.players[11].motion.facing==4)
	var response := {1:11,2:600,3:110,4:2,5:3,6:"600_110|900_110",7:200,8:130,9:7}
	var moving = wire.frame(211,driver.Proto.encode("load_already_data",response))
	driver.ingest(moving+wire.frame(211,driver.Proto.encode("load_already_data",response.merged({1:12,5:8},true))))
	game.apply_motion(driver.take_motion())
	var guest = game.players[11]
	assert(guest.motion.path==[Vector2(900,110)] and guest.point==Vector2(600,110) and guest.motion.facing==2)
	assert(driver.peers[11][51]==7 and driver.bots[12][51]==2)
	check_nearby(game,driver,guest)
	assert(game.players[12].posture.seated and game.players[12].point==Vector2(600,110))
	print("PASS independent player and bot frames, pre-spawn gear, buffs, 211 camp, path, seat")
	driver.ingest(wire.frame(177,"11:Tea")+wire.frame(211,driver.Proto.encode("load_already_data",response.merged({2:90,9:12},true))))
	game.apply_motion(driver.take_motion())
	game.stalls(driver.peers)
	assert(game.vendors[11]=="Tea" and guest.posture.seated and not guest.motion.path)
	assert(guest.point==Vector2(90,110) and driver.peers[11][51]==7)
	driver.ingest(first+second+wire.frame(50074,"12:56"))
	driver.advance_people(10)
	assert(wire.sent(driver)==[211,"9:11"] and wire.sent(driver)==[211,"9:12"])
	game.apply_motion(driver.take_motion())
	assert(not is_same(guest,game.players[11]) and game.players.size()==2)
	var walk := response.duplicate()
	walk.erase(6)
	walk[5] = 2
	driver.ingest(wire.frame(211,driver.Proto.encode("load_already_data",walk)))
	var order:Dictionary = driver.take_motion()[0]
	assert(order.walk and order.to==Vector2(200,130) and order.nodes=="")
	var bot_death = wire.frame(211,driver.Proto.encode("load_already_data",walk.merged({1:12,5:10},true)))
	# The C++ queue reads the clock before fallen_at does, so the lower bound starts here.
	var before := Time.get_ticks_msec()
	driver.ingest(bot_death)
	game.apply_motion(driver.take_motion())
	assert(game.players[12].hp==0 and driver.bots[12][16]==100)
	# An explicit death on load retires the bot sprite, not its server-side record.
	var peer_death = wire.frame(211,driver.Proto.encode("load_already_data",walk.merged({5:10},true)))
	var stage = driver.bot_stage
	var start:int = stage.fallen_at[12]
	driver.ingest(bot_death+peer_death)
	assert(stage.fallen_at[12]==start and driver.player_stage.fallen_at.is_empty())
	game.apply_motion(driver.take_motion())
	stage.advance(11,driver.steering,before+2999)
	assert(driver.steering.is_empty() and game.players.has(12))
	game.relations.target = 12
	stage.advance(12,driver.steering,start+3000)
	game.apply_motion(driver.take_motion())
	assert(not game.players.has(12) and not stage.live.has(12) and game.relations.target==0)
	assert(driver.bots.has(12) and game.players.has(11) and driver.player_stage.live.has(11))
	driver.ingest(bot_death)
	assert(driver.steering.is_empty())
	# Reusing the same ID must not let an earlier timer remove the new actor.
	driver.ingest(second)
	driver.advance_people(15)
	assert(wire.sent(driver)==[211,"9:12"])
	driver.ingest(bot_death+second)
	start = stage.fallen_at[12]
	driver.advance_people(20)
	assert(wire.sent(driver)==[211,"9:12"] and stage.fallen_at.is_empty())
	game.apply_motion(driver.take_motion())
	stage.advance(21,driver.steering,start+3000)
	assert(driver.steering.is_empty() and game.players[12].hp==100)
	# Damage results never replace a bot's life. Only an already empty
	# life bar at result processing time starts its death animation.
	var hit := {1:9,2:12,3:4,4:100,5:0}
	driver.ingest(wire.frame(45014,driver.Proto.encode("skill_result",hit)))
	assert(driver.take_hits().size()==1 and stage.fallen_at.is_empty() and driver.bots[12][16]==100)
	driver.ingest(wire.frame(166,driver.Proto.encode("sprite_life_change_data",{1:12,2:0,5:100})))
	assert(driver.bots[12][16]==0 and stage.fallen_at.is_empty())
	driver.ingest(wire.frame(45014,driver.Proto.encode("skill_result",hit.merged({3:0},true))))
	assert(stage.fallen_at.is_empty())
	var results := PackedByteArray()
	driver.Proto.append_value(results,1,"skill_result",hit.merged({1:11,5:30},true))
	driver.ingest(wire.frame(45022,results))
	assert(stage.fallen_at.has(12) and driver.bots[12][16]==0 and driver.take_hits().is_empty())
	driver.ingest(first+second+wire.frame(127,"11:0")+wire.frame(50074,"12:55")+moving)
	driver.advance_people(25)
	game.apply_motion(driver.take_motion())
	assert(not game.players and not driver.frames and not driver.peers and not driver.bots)
	assert(not driver.player_stage.live and not driver.bot_stage.live and not stage.fallen_at)
	driver.ingest(first+second)
	driver.map_change(driver.Proto.encode("scmap_change",{1:9,3:59,4:5,5:20,7:-1}))
	driver.advance_people(30)
	assert(driver.transfer and not driver.player_stage.pending and not driver.bot_stage.pending)
	assert(not driver.steering and not driver.frames)
	game.free()
	driver.free()
	print("PASS stall override, replace, death, late reply, removal, cancelled arrivals and map reset")

static func check_nearby(game,driver,guest):
	var roster := {11:driver.peers[11],13:{1:13,2:"Other",13:300,14:110}}
	var actors := {11:guest,13:{"point":Vector2(300,110)}}
	var data := {"nearby":roster,"members":{},"relation":{10:3},"duel_id":-1,"hostile":{}}
	var origin := Vector2(0,110)
	var model = game.relations
	var rows:Dictionary = model.refresh(data,origin,actors,true,{},true)
	assert(rows.enemies[0].id==13 and rows.enemies[1].distance==600)
	var start:Vector2 = guest.point
	guest.point = Vector2(300.9,110)
	rows = model.refresh(data,origin,actors,true,{},true)
	assert(rows.enemies[0].id==11 and rows.enemies[0].distance==300)
	guest.point = Vector2(1500.9,110)
	var label = rows.near[0]
	assert(is_same(model.refresh(data,origin,actors,true,{},true).near[0],label))
	guest.point.x = 1501
	assert(not is_same(model.refresh(data,origin,actors,true,{},true).near[0],label))
	# The same role ID can be queued while its previous actor is still on screen.
	roster[11] = roster[11].duplicate()
	roster[11][13] = 120
	roster[11][14] = 110
	assert(model.refresh(data,origin,actors,true,{},true).enemies[0].distance==120)
	guest.point = start
