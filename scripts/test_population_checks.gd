# Người, quái, NPC, cổng và hội thoại trên bản đồ.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_labels,
		check_creatures,
		check_frame_limits,
		check_gameplay_baseline,
		check_resource_slices,
		check_population]

func check_crowd():
	preload("res://tests/monster_player.gd").run(preload("res://src/game/stage/crowd.gd"),
		preload("res://src/game/stage/monster_player.gd"))
	preload("res://tests/monster_player.gd").headers(root,preload("res://src/game/stage/crowd.gd"),
		preload("res://src/ui/monster_headers.gd"))
	await preload("res://tests/unit_animation.gd").run(root,preload("res://src/infra/content/unit_animation.gd"),
		preload("res://src/infra/content/updater.gd"),preload("res://src/game/stage/crowd.gd"),
		preload("res://src/infra/content/unit_players.gd"))
	var crowd = preload("res://src/game/stage/crowd.gd").new()
	var area := Rect2(0,0,100,100)
	var origin := Vector2(0,100)
	crowd.reset(true,{"portal":[[2,"Town",80,40,10]]})
	crowd.replace({"units":[[20,53,"Visible",50,50,3,false],[21,63,"Away",200,50,2,true]]})
	var items:Array = crowd.visible(area,origin)
	assert(items.size()==2)
	var gate:Dictionary = crowd.next(items)
	assert(gate.resource=="portal" and crowd.next(items).is_empty())
	crowd.complete(gate,{"image":1,"frames":[[0],[1],[2],[3]]})
	assert(crowd.frame(items[0],0.75).rect==[3] and crowd.frame(items[0],1.0).rect==[0])
	var npc:Dictionary = crowd.next(items)
	assert(npc.resource=="53" and npc.direction==3)
	crowd.reset(true,{})
	crowd.complete(npc,{"image":1,"frames":[[0]]})
	assert(crowd.clips.is_empty() and crowd.visible(area,origin).is_empty())
	crowd.replace({"units":[[1,50,"A",15,10,7,true],[2,20,"B",25,20,0,false]]})
	items = crowd.visible(area,origin)
	crowd.complete(crowd.next(items),{})
	assert(crowd.next(items).resource=="20")
	print("PASS portal and resident visibility, clip timing, stale response and missing clip")

func check_gates():
	var gates = preload("res://src/game/gates.gd").new()
	var portals := [[99,"Town",200,100,10,7,1330,2530,100]]
	var tables := {"10":{"Level":15}}
	var point := Vector2(101,100)
	assert(gates.poll(2,Vector2(100,100),15,portals,tables).is_empty())
	assert(gates.poll(2,Vector2(99,100),15,portals,tables).is_empty())
	assert(gates.describe(portals[0],{}).is_empty())
	for name in ["city","village","faction","fight"]:
		tables["10"].MapType = name
		var info:Dictionary = gates.describe(portals[0],tables)
		assert(info.type==["city","village","faction","fight"].find(name))
		assert(info.id==7 and info.exit==Vector2i(1330,2530) and info.level==15)
		assert(info.resource=="passerby164" and info.radius==100 and info.name=="Town")
	assert(gates.poll(1.99,point,12,portals,tables).is_empty())
	assert(gates.poll(0.02,point,12,portals,tables).has("warning"))
	assert(gates.poll(2,point,12,portals,tables).is_empty())
	assert(gates.poll(2,point-Vector2.RIGHT,12,portals,tables).is_empty())
	assert(gates.poll(2,point,12,portals,tables).has("warning"))
	assert(gates.poll(2,point,15,portals,tables)=={"map":10,"key":7,"x":1330,"y":2530,"distance":99.0,"radius":100.0})
	var driver = preload("res://src/infra/network/driver.gd").new()
	var proto = preload("res://src/infra/network/proto.gd")
	driver.role_id = 9
	driver.active = true
	driver.map_id = 1
	for error in [0,1,2,3,4,5,6]:
		driver.portal_error = ""
		driver.map_change(proto.encode("scmap_change",{1:9,3:10,7:error}))
		assert(driver.active and driver.map_id==1 and driver.portal_error.is_empty()==(error==5))
	driver.map_change(proto.encode("scmap_change",{1:9,3:10,7:5,8:71}))
	assert(driver.rejection=={"id":71,"goal":10})
	driver.map_change(proto.encode("scmap_change",{1:10,3:10,7:-1}))
	assert(driver.active and not driver.transfer)
	driver.map_change(proto.encode("scmap_change",{1:9,3:10,4:300,5:500,6:3,7:-1}))
	assert(driver.transfer and not driver.active and driver.spawn==Vector2(300,500) and driver.character[15]==3)
	driver.free()
	print("PASS portal radius, level, warning reset, errors, role and destination")

func check_steering():
	var motion = preload("res://src/game/motion.gd").new()
	var driver = preload("res://src/infra/network/driver.gd").new()
	var world = preload("res://src/game/world/terrain.gd").new()
	var proto = preload("res://src/infra/network/proto.gd")
	world.side = 64
	world.mask.resize(4096)
	world.mask.fill(1)
	world.zones.resize(4096)
	driver.role_id = 5
	driver.character = {1:5,16:300,50:10}
	driver.receive_motion(45019,proto.encode("g2_c_move_speed_changed",{1:6,2:66}))
	assert(driver.character[50]==10)
	driver.receive_motion(45019,proto.encode("g2_c_move_speed_changed",{1:5,2:20}))
	assert(driver.character[50]==20)
	var move := proto.encode("sprite_notify_other_move_data",{1:5,2:600,3:100,4:800,5:100,6:"600_100|700_100|800_100",7:2})
	driver.receive_motion(107,move)
	var event:Dictionary = driver.take_motion()[0]
	assert(driver.take_motion().is_empty())
	var start := Vector2(100,100)
	assert(motion.redirect(world,start+Vector2.RIGHT,event)==start+Vector2.RIGHT)
	var pos:Vector2 = motion.redirect(world,start,event)
	assert(pos==Vector2(600,100) and motion.path.size()==2)
	pos = motion.advance(world,pos,Vector2.ZERO,20,0,0.1)
	assert(pos==Vector2(615,100) and motion.packet.is_empty())
	driver.receive_motion(413,proto.encode("sprite_stop_move",{1:5,2:635,3:100,5:15,6:2}))
	var stop:Dictionary = driver.take_motion()[0]
	assert(driver.character[50]==15)
	pos = motion.redirect(world,pos,stop)
	assert(pos==Vector2(635,100) and motion.facing==2 and motion.path.is_empty())
	stop.stop = Vector2(700,100)
	assert(motion.redirect(world,pos,stop)==pos and not motion.path.is_empty())
	assert(motion.advance(world,pos,Vector2.ZERO,15,10,1)==stop.stop and motion.facing==2)
	event.nodes = "600_100|bad"
	motion.redirect(world,pos,event)
	assert(motion.path.is_empty())
	driver.character[16] = 0
	driver.receive_motion(107,move)
	assert(driver.take_motion().is_empty())
	driver.free()
	world.free()
	print("PASS movement correction, speed change, stop distance and final direction")

func check_component():
	var loader = preload("res://src/infra/content/asset_loader.gd").new()
	var image := Image.create(4,4,false,Image.FORMAT_RGBA8)
	var path := "user://check-layer.zip"
	for part in [0,1,5,6,7,8,9,12,13,14,16,4,5.5]:
		var archive := ZIPPacker.new()
		assert(archive.open(path)==OK)
		archive.start_file("clip.png")
		archive.write_file(image.save_png_to_buffer())
		archive.close_file()
		archive.start_file("parts.json")
		archive.write_file(JSON.stringify([[0,part,1,1,2,2,-1,-2]]).to_utf8_buffer())
		archive.close_file()
		archive.close()
		var data:Dictionary = loader.component(path)
		if part==4 or part==5.5:
			assert(data.is_empty())
		else:
			assert(data.has("frames") and data.frames[0].has(part))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func check_spell_frames():
	preload("res://tests/effect_animation.gd").run(preload("res://src/infra/content/effect_animation.gd"),
		preload("res://src/infra/content/updater.gd"),preload("res://src/game/magic.gd"))
	const Loader = preload("res://src/infra/content/updater.gd")
	var digest := "a".repeat(64)
	var entry := {"sha256":digest,"url":"regions/"+digest+".zip","size":42}
	var row := {"Fly":[],"FadeOut":[null],"Explode":[entry]}
	for index in 16:
		row.Fly.append(entry.merged({"slot":index}))
	for index in 16:
		assert(Loader.spell_item(row,"Fly",index).slot==index)
		assert(Loader.spell_item(row,"Explode",index)==entry)
		assert(not Loader.spell_item(row,"FadeOut",index))
	assert(not Loader.spell_item(row,"Fly",16))
	assert(not Loader.spell_item(row,"Fly",-1))
	assert(not Loader.spell_item(row,"Unknown",0))
	row.Fly.pop_back()
	assert(not Loader.spell_item(row,"Fly",0))

func check_players():
	preload("res://tests/role_scene.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://src/game/field.gd"))
	var actor = preload("res://src/game/field.gd").new()
	root.add_child(actor)
	actor.visuals = {"portraits":{}}
	actor.motion.tired = true
	var movement := [{"walk":false,"from":Vector2.ZERO,"nodes":"0_0|0_60"}]
	var stats := {"values":[45,60,20],"limits":[100,90,80]}
	actor.steer(stats,movement)
	assert(not actor.motion.walking and not actor.motion.tired)
	stats.values[2] = 4
	actor.steer(stats,movement)
	# Remote movement enforces walking strictly below 5%, local requests at or below.
	assert(not actor.motion.walking and actor.motion.tired)
	stats.values[2] = 3
	actor.steer(stats,movement)
	assert(actor.motion.walking and actor.motion.tired)
	actor.free()
	check_component()
	check_spell_frames()
	var driver = preload("res://src/infra/network/driver.gd").new()
	var codec = preload("res://src/infra/network/proto.gd")
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	driver.role_id = 9
	driver.character = {1:9,16:300,50:10}
	var data := codec.encode("role_data_mini",{2:12,3:"Guest",8:210,9:100,10:2,11:120,12:240,14:10,24:1})
	driver.receive_player(110,data)
	driver.receive_player(110,data)
	driver.advance_people(5)
	driver.advance_people(10)
	game.apply_motion(driver.take_motion())
	assert(game.players.size()==1 and game.players[12].plain and game.players[12].point==Vector2(210,100))
	assert(driver.peers[12][16]==120 and driver.peers[12][17]==240)
	driver.receive_motion(107,codec.encode("sprite_notify_other_move_data",{1:12,2:210,3:100,4:330,5:100,6:"210_100|330_100",7:3}))
	driver.receive_motion(45019,codec.encode("g2_c_move_speed_changed",{1:12,2:20}))
	game.apply_motion(driver.take_motion())
	game.base_clips = {"FreeRun":{"count":8,"period":30},"FreeNormalStand":{"count":10,"period":100}}
	var area := Rect2(0,0,600,600)
	var list:Array = game.advance_players(0.1,Vector2(0,200),area)
	assert(list.size()==1 and list[0].pos==Vector2(240,100) and list[0].player=="FreeRun")
	assert(list[0].frame/8==6)
	game.online = true
	for direction in 8:
		game.motion.facing = direction
		game.step(0.0)
		assert(game.pad.octant==direction)
		game.players[12].motion.facing = direction
		var pose:Array = game.advance_players(0.0,Vector2(0,200),area)
		assert(pose[0].frame/10==direction)
	assert(game.hero==Vector2(7800,3400) and driver.character[50]==10)
	driver.receive_motion(413,codec.encode("sprite_stop_move",{1:12,2:250,3:100,5:15,6:4}))
	game.apply_motion(driver.take_motion())
	assert(game.players[12].point==Vector2(250,100))
	driver.receive_player(50134,codec.encode("role_data_mini",{2:12,15:20}))
	game.apply_motion(driver.take_motion())
	assert(not game.players[12].plain)
	var parts := {"MaleArmor":{"0":"armor00"},"FemaleArmor":{"0":"armor00"},
		"MaleWeapon":{"0":"kongshou","1":"danshoujian01"},"FemaleWeapon":{"0":"kongshou"},
		"MaleHead":{"0":"helm00","1":"helm11"},"FemaleHead":{"0":"helm00","1":"helm01"},
		"Rider":{"1":"horse01"}}
	game.visuals = {"parts":parts}
	game.items = {"3737":{"ResMale":1,"ResFemale":1}}
	var gear := [100,0,3737,0,3737]
	var look := preload("res://src/game/presentation.gd")
	assert(look.wardrobe(parts,game.items,true,gear,false).Head=="helm11")
	var alt:Dictionary = look.wardrobe(parts,game.items,false,gear,true)
	assert(alt.Head=="helm01" and alt.Rider=="horse01" and alt.Armor=="armor00" and alt.Mantle=="")
	driver.receive_player(50134,codec.encode("role_data_mini",{2:12,16:3737,20:3737}))
	game.apply_motion(driver.take_motion())
	game.base_clips.MeleeWNormalStand = {"count":10,"period":100}
	var armed:Array = game.advance_players(0.1,Vector2(0,200),area)
	assert(armed.size()==1 and armed[0].player=="MeleeWNormalStand" and game.players[12].skin.Rider=="")
	driver.receive_player(50134,codec.encode("role_data_mini",{2:12,20:3737}))
	game.apply_motion(driver.take_motion())
	assert(game.players[12].plain and game.players[12].pose_set=="Free")
	driver.receive_player(127,"12:0".to_utf8_buffer())
	game.apply_motion(driver.take_motion())
	assert(game.players.is_empty() and driver.peers.is_empty())
	driver.free()
	game.free()
	print("PASS nearby player join, deduplication, path, stop, gear and leave")

func check_conversation():
	var driver = preload("res://src/infra/network/driver.gd").new()
	var view = preload("res://src/ui/conversation.gd").new()
	root.add_child(view)
	const Codec = preload("res://src/infra/network/proto.gd")
	var fields := {1:5,2:40,3:"Text",4:{7:"Choice"},7:{99:"ref"}}
	driver.population.receive(408,Codec.encode("npcrole",{1:40,2:21,3:"Visitor"}),1)
	driver.dialog_frame(50005,Codec.encode("g2_c_lua_npcdialog",fields))
	view.display(driver.take_dialog())
	assert(view.visible and view.header.text=="Visitor" and not view.accept.visible)
	view.answer(7)
	var click:Dictionary = view.drain()[0]
	var answer = Codec.decode("c2_g_lua_npcdialog",driver.reply_bytes(click))
	assert(answer[1]==5 and answer[2]==40 and answer[3]==7 and answer[5][99]=="ref")
	fields[1] = 6
	fields[5] = [{1:31,2:2,3:1}]
	fields[6] = true
	driver.dialog_frame(50005,Codec.encode("g2_c_lua_npcdialog",fields))
	assert(driver.reply_bytes(click).is_empty())
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.items = {"31":{"Name":"Item","IconBundleDir":"D","Icon":"N"}}
	view.display(game.describe_dialog(driver.take_dialog()))
	assert(view.current.items[0].name=="Item" and view.current.items[0].icon.is_empty())
	var mixed:Dictionary = game.describe_dialog({"items":[{"id":999},{"id":31,"quantity":1,"bound":0}]})
	assert(mixed.items.size()==1 and mixed.items[0].index==1)
	game.free()
	assert(view.current.choices.is_empty() and view.accept.visible and view.accept.disabled)
	view.pick(0)
	view.confirm()
	var item = Codec.decode("c2_g_lua_npcdialog",driver.reply_bytes(view.drain()[0]))
	assert(item[3]==0 and item[4][1]==31 and item[4][2]==2 and item[4][3]==1)
	driver.dialog_frame(50033,[])
	view.display(driver.take_dialog())
	assert(not view.visible)
	view.free()
	driver.free()
	preload("res://tests/npc_options.gd").run(root,preload("res://src/game/field.gd").new(),preload("res://src/game/npc_shortcut.gd").new(),
		preload("res://src/ui/npc_talk.gd").new(),preload("res://src/ui/conversation.gd").new(),preload("res://src/infra/network/driver.gd").new(),Codec,preload("res://src/ui/item_details.gd").new())
	print("PASS NPC options, item selection, parameters, replacement and close")

func check_population():
	preload("res://tests/monster_scene.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://src/game/field.gd"))
	await check_crowd()
	check_gates()
	check_steering()
	check_players()
	check_conversation()
	const Codec = preload("res://src/infra/network/proto.gd")
	var state = preload("res://src/infra/network/population.gd").new()
	var npc := Codec.encode("npcrole",{1:21,2:90,3:"A",5:40,6:50,7:1,8:3})
	state.receive(408,npc,1)
	state.receive(408,Codec.encode("npcrole",{1:21,2:95,3:"B"}),1)
	assert(state.drain().units==[[21,90,"A",40,50,3,false]])
	state.receive(409,"21:2".to_utf8_buffer(),1)
	assert(state.drain().is_empty())
	state.receive(409,"21:1".to_utf8_buffer(),1)
	assert(state.drain().units.is_empty())
	var unit := {1:66,2:"Fox",6:101,7:202,8:4,9:0,11:7}
	state.receive(122,Codec.encode("monster_data",unit),1)
	assert(state.drain().units.is_empty())
	unit[9] = 250
	state.receive(122,Codec.encode("monster_data",unit),1)
	assert(state.stage.advance(5)==66)
	assert(state.drain().units==[[66,7,"Fox",101,202,4,true]])
	state.receive(127,"66:3".to_utf8_buffer(),1)
	assert(state.drain().units.is_empty())
	state.receive(408,npc,1)
	state.clear()
	assert(state.drain().is_empty() and state.residents.is_empty())
	print("PASS NPC duplicate, removal by map, monster HP, departure, reset")

func check_creatures():
	preload("res://tests/monster_effect.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"))
	preload("res://tests/monster_guards.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/spells.gd"))
	var driver = preload("res://src/infra/network/driver.gd").new()
	var codec = preload("res://src/infra/network/proto.gd")
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	driver.character = {1:9}
	preload("res://tests/monster_rank.gd").run(game,driver,codec)
	driver.population.receive(122,codec.encode("monster_data",{1:490,2:"Target",6:210,7:100,8:0,9:100,10:100,11:9,13:10}),55)
	var data := {"monsters":driver.population.monsters,"steering":[]}
	game.creature_step(data,0)
	var crowd = game.stage.sprites.crowd
	crowd.reset(true,{})
	crowd.replace({"units":[[490,9,"Target",210,100,0,true]]})
	var area := Rect2(0,0,500,500)
	var origin := Vector2(0,300)
	game.show_creatures()
	var items:Array = crowd.visible(area,origin)
	var first:Dictionary = crowd.next(items)
	crowd.complete(first,{"image":1,"frames":[[0]]})
	crowd.next(items)
	driver.receive_motion(107,codec.encode("sprite_notify_other_move_data",{1:490,2:210,3:100,4:330,5:100,6:"210_100|330_100",7:3}))
	data.steering = driver.take_motion()
	game.creature_step(data,0.2)
	assert(data.monsters[490][6]==240 and driver.population.monsters[490][6]==210)
	game.show_creatures()
	items = crowd.visible(area,origin)
	var east:Dictionary = crowd.next(items)
	assert(is_equal_approx(items[0].phase,200.0/game.creatures[490].motion.cycle_ms(10)))
	assert(east.direction==6 and east.motion=="normalrun" and items[0].pos==Vector2(240,200))
	assert(crowd.frame(items[0],0).image==1)
	crowd.complete(east,{})
	game.show_creatures()
	assert(crowd.next(crowd.visible(area,origin)).motion=="normalstand1")
	driver.receive_motion(413,codec.encode("sprite_stop_move",{1:490,2:250,3:100,5:15,6:4}))
	data = {"monsters":driver.population.monsters,"steering":driver.take_motion()}
	game.creature_step(data,0.2)
	assert(game.creatures[490].point==Vector2(250,100) and game.creatures[490].motion.facing==4)
	driver.active = true
	driver.role_id = 9
	game.spells = preload("res://src/game/spells.gd").new({"skills":{
		"2":{"FixedAttackActionCount":-1,"IsSkillNoAddAttackSpeedCooldown":false},
		"3":{"FixedAttackActionCount":2,"IsSkillNoAddAttackSpeedCooldown":false},
		"4":{"FixedAttackActionCount":-1,"IsSkillNoAddAttackSpeedCooldown":true}}})
	driver.ingest(packed_frame(45025,codec.encode("g2_c_attack_speed_changed",{1:490,2:50,3:30})))
	driver.ingest(packed_frame(45010,codec.encode("g2_c_use_skill",{1:490,2:6,3:2,4:349,5:100})))
	data.steering = driver.take_motion()
	game.creature_step(data,0.1)
	var actor:Dictionary = game.creatures[490]
	assert(actor.action=="attack1" and actor.point.x==250 and is_equal_approx(actor.period,0.4))
	assert(driver.take_casts().is_empty())
	data.steering = []
	game.creature_step(data,0.31)
	assert(actor.action=="fightstand")
	game.creature_step(data,9.6)
	assert(actor.action=="normalstand1")
	for skill in [3,4]:
		driver.ingest(packed_frame(45010,codec.encode("g2_c_use_skill",{1:490,2:7,3:skill,4:350,5:100,6:true})))
		data.steering = driver.take_motion()
		game.creature_step(data,0.01)
		assert(actor.action=="attack2" and actor.point.x==350 and actor.motion.facing==7)
		assert(is_equal_approx(actor.period,0.35 if skill==3 else 0.2))
		assert(actor.attack_count==(2 if skill==3 else 1))
	data = {"monsters":driver.population.monsters,"steering":[]}
	driver.ingest(packed_frame(45014,codec.encode("skill_result",{1:9,2:490,3:5,4:100,5:0})))
	game.creature_step(data,0)
	assert(game.creatures.is_empty() and game.fallen.has(490))
	crowd.reset(true,{})
	game.show_creatures()
	var dying:Array = crowd.visible(area,origin)
	var death:Dictionary = crowd.next(dying)
	assert(death.motion=="die" and dying[0].pos.x==350)
	crowd.complete(death,{"image":1,"frames":[[1],[2],[3]]})
	game.creature_step(data,0.5)
	game.show_creatures()
	assert(crowd.frame(crowd.visible(area,origin)[0],0.0).rect==[3])
	game.creature_step(data,2.49)
	assert(game.fallen.size()==1)
	game.creature_step(data,0.02)
	game.show_creatures()
	assert(crowd.frame(crowd.visible(area,origin)[0],0.0).rect==[3])
	driver.revived(codec.encode("monster_realive_data",{1:490,2:210,3:100,4:7,6:50}))
	data.steering = driver.take_motion()
	game.creature_step(data,0)
	assert(game.creatures[490].point.x==210 and game.creatures[490].action=="normalstand1")
	driver.drop()
	game.free()
	driver.free()

func check_frame_limits():
	var wire = preload("res://src/infra/network/wire.gd")
	var login := "080000006400313a6f6b3a30".hex_decode()
	var play := "030000006a0031".hex_decode()
	var stream := login+play
	var envelope := PackedByteArray([255,254])+login+PackedByteArray([253])
	assert(wire.new().feed(envelope.slice(2,-1))==[[100,login.slice(6)]])
	for split in range(1,login.size()):
		var reader = wire.new()
		assert(reader.feed(login.slice(0,split)).is_empty())
		assert(reader.feed(login.slice(split))==[[100,"1:ok:0".to_utf8_buffer()]])
	for chunk in [1,2,5,6,7,19]:
		var reader = wire.new()
		var frames := []
		for start in range(0,stream.size(),chunk):
			frames.append_array(reader.feed(stream.slice(start,start+chunk)))
		assert(frames==[[100,login.slice(6)],[106,play.slice(6)]])
	for length in [0,1,-1,131072,2147483647]:
		var reader = wire.new()
		var invalid := login.duplicate()
		invalid.encode_s32(0,length)
		assert(reader.feed(invalid).is_empty() and reader.failed)
		assert(reader.feed(play).is_empty())
	for count in [0,4096,131069]:
		var body := PackedByteArray()
		body.resize(count)
		for i in count:
			body[i] = (i*17)&255
		var frame := play.slice(0,6)+body
		frame.encode_u32(0,count+2)
		var reader = wire.new()
		var frames := []
		for start in range(0,frame.size(),4093):
			frames.append_array(reader.feed(frame.slice(start,start+4093)))
		assert(frames==[[106,body]])
	for count in [0,1,32,131060,131061,131072]:
		var body := PackedByteArray()
		body.resize(count+4)
		for i in body.size():
			body[i] = i&255
		var frame:PackedByteArray = wire.payload(100,body.slice(2,-2),500)
		if count>131060:
			assert(frame.is_empty())
		else:
			for i in frame.size():
				frame[i] ^= wire.MASK
			assert(frame.size()==count+11 and frame.decode_u32(0)==count+7)
			assert(frame.decode_u16(4)==100 and frame.slice(11)==body.slice(2,-2))
			# No shared packet to finalize again. A subsequent encode cannot
			# alter the length, command or payload of this one.
			var saved := frame.duplicate()
			var another:PackedByteArray = wire.payload(101,body.slice(2,-2),501)
			another.fill(0)
			assert(frame==saved)
	var parser = wire.new()
	assert(parser.feed(PackedByteArray()).is_empty())
	assert(parser.feed(login.slice(0,login.size()-1)).is_empty())
	parser = wire.new()
	parser.offset = 7
	var shifted := play.duplicate()
	shifted.encode_u16(4,113)
	assert(parser.feed(shifted+login)==[[106,play.slice(6)],[100,login.slice(6)]])
	for code in [20,100,101]:
		var encoded:PackedByteArray = wire.payload(code,play,5,7)
		assert((encoded.decode_u16(4)^0x8c8c)==(code+7 if code>100 else code))
	var driver = preload("res://src/infra/network/driver.gd").new()
	assert(driver.write_frame(PackedByteArray())==ERR_INVALID_DATA)
	driver.free()
	print("PASS protocol splits, coalescing and payload limits")

func check_gameplay_baseline():
	var tasks = preload("res://src/game/tasks.gd").new()
	assert(not tasks.ready({2:123,3:100}))
	for kind in [0,8,9]:
		tasks.start({"123":{"TargetType":kind,"TargetNum":5}},[],[])
		for value in [0,1,2]:
			assert(tasks.ready({2:123,3:value})==(value>=1))
	for kind in [1,2,3,4,5,6,7,10,11,12]:
		tasks.start({"123":{"TargetType":kind,"TargetNum":5}},[],[])
		for value in [4,5,6]:
			assert(tasks.ready({2:123,3:value})==(value>=5))
	for kind in [-1,999]:
		tasks.start({"123":{"TargetType":kind,"TargetNum":1}},[],[])
		assert(not tasks.ready({2:123,3:100}))
	var bag = preload("res://src/game/inventory.gd").new()
	for empty in [null,[]]:
		bag.load_role(empty)
		assert(bag.first(3).is_empty())
	var loose := {1:100,3:-1,7:0,9:1,11:1}
	bag.load_role([loose,{1:101,3:3},{1:102,3:0}])
	assert(bag.first(3)[1]==101)
	bag.load_role([loose,{1:101,3:0}])
	assert(bag.first(3).is_empty())
	bag.load_role([{1:100,3:3},{1:101,3:-1,7:0,9:1,11:1},{1:102,3:3}])
	assert(bag.first(3)[1]==100 and bag.worn.size()==1 and bag.worn[3][1]==102)
	print("PASS objective kinds, missing quest, empty bag and duplicate slots")

func check_resource_slices():
	const Bundle = preload("res://src/infra/content/legacy_bundle.gd")
	const Manifest = preload("res://src/infra/content/release_xml.gd")
	const VoiceService = preload("res://src/infra/network/voice_service.gd")
	assert(VoiceService.label_hash("")=="D41D8CD98F00B204E9800998ECF8427E")
	assert(VoiceService.label_hash("abc")=="900150983CD24FB0D6963F7D28E17F72")
	assert(VoiceService.label_hash("ế")==VoiceService.label_hash("?"))
	var entry := {"ID":1,"FileSize":2147483647,"Name":"Đồng bằng","MD5":"x","IsEncryption":false}
	var zip := {"ID":2,"FileSize":2147483647,"Name":"a.zip","MD5":"y","Flag":1,"IsMap":false,"IsFistDownload":true}
	var xml := Manifest.encode({"File":[entry],"Zip":[zip]})
	assert(xml.contains('IsFistDownload="true"') and not xml.contains("IsFirstDownload"))
	var parsed := Manifest.parse(xml.to_utf8_buffer(),false)
	var list := Manifest.initial(parsed)
	assert(list.bytes==4294967294 and list.items.size()==2)
	assert(Manifest.parse("<UpdateList><File/></UpdateList>".to_utf8_buffer(),false).is_empty())
	for size in [136,140,256,1024,300002]:
		var raw := PackedByteArray()
		raw.resize(size)
		for index in size:
			raw[index] = (31*index+97)&255
		var key := PackedByteArray()
		for i in 128:
			key.append((i*17+1)&255)
		var writer := Bundle.new()
		assert(writer.open(raw.duplicate(),key))
		writer.encode()
		assert(writer.block.slice(0,136)==raw.slice(0,136))
		if size>136:
			assert(writer.block!=raw)
		if size==300002:
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(writer.block)
			assert(digest.finish().hex_encode()=="4f3539d65a7313c8c7d66b8e905fd411b6fbde2e911478e709453375758691e5")
		for limit in [31,65536]:
			var reader := Bundle.new()
			assert(reader.open(writer.block.duplicate(),key))
			assert(reader.step(0)==ERR_INVALID_PARAMETER)
			var frames := 0
			while reader.step(limit)==ERR_BUSY:
				frames += 1
			assert(reader.block==raw and (size!=300002 or frames>0))
	print("PASS resource header, slices, initial download and label hashes")

func check_labels():
	preload("res://tests/portals.gd").run(preload("res://src/game/stage/portals.gd").new())
	preload("res://tests/role_headers.gd").run(root,preload("res://src/game/role_headers.gd"),preload("res://src/ui/role_headers.gd").new())
	preload("res://tests/monster_headers.gd").run(root,preload("res://src/ui/monster_headers.gd").new())
	preload("res://tests/monster_face.gd").run(root,preload("res://src/game/field.gd").new(),preload("res://src/game/monster_pick.gd").new(),preload("res://src/ui/monster_face.gd").new())
	preload("res://tests/actor_opacity.gd").run(preload("res://src/game/opacity.gd"),preload("res://src/game/resident_opacity.gd").new())
	preload("res://tests/actor_opacity.gd").packets(root,preload("res://src/infra/network/driver.gd").new(),preload("res://src/infra/network/proto.gd"),preload("res://src/game/field.gd").new())
