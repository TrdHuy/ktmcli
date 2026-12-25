extends SceneTree

const Background = preload("res://src/game/character_background.gd")
const Headers = preload("res://src/game/role_headers.gd")
const Radar = preload("res://src/game/radar.gd")

func _init():
	call_deferred("verify")

func icon(state:Dictionary,session:Dictionary) -> String:
	var radar := Radar.project(state,session,[],true,true)
	for row in radar.rows:
		if row.key=="r12":
			return row.sprite
	return ""

func verify():
	check_role_slots()
	await gear_timing()
	check_glow_clock()
	check_reuse()
	await activation()
	var state := {"title":"Local","hero":Vector2.ZERO,"focus":Vector2(300,100),"zoom":1.0,
		"trial":{"actors":0},"display":[0,0,0,0,0,0,0],"vitals":{},
		"players":[{"id":12,"pos":Vector2(50,100)}]}
	var peer := {1:12,2:"Peer",10:0,11:3,13:40,14:10,16:80,17:100,34:8,35:11}
	var session := {"phase":"playing","local_id":11,"role_extra":{34:8,35:11},
		"nearby":{12:peer},"bot_headers":{},"members":{12:{}},"relation":{},"duel_id":-1,"hostile":{},
		"pk_value":1,"wealth":0,"chosen":-1,"riding":false,"residents":{},"gather_points":{},
		"npc_states":[],"monsters":{},"steering":[]}
	var background := Background.new()
	state.role_status = background.samples
	background.update(session,true,0)
	background.update(session,true,199)
	assert(icon(state,session)=="" and Headers.project(state,session,{},true)[0].team=="")
	var initial:Array = Headers.project(state,session,{},true)
	assert(initial[1].color==Color("2effd9") and initial[1].hp_color==Color("2eff5f"))
	background.update(session,true,200)
	var teammate:Array = Headers.project(state,session,{},true)
	# RestoreColor reads the prefab, which differs from the initial spawn.
	assert(teammate[1].color==Color(0.3443396,1,0.478243))
	assert(teammate[1].hp_color==Color(0.16907978,1,0))
	assert(teammate[0].color==Color("2effb2") and teammate[0].hp_color==Color("2eff5f"))
	assert(icon(state,session)=="Teammate Icon")
	var style = background.samples[12].display
	var owner = background.samples[11].display
	assert(owner.show_mp and not style.show_mp and owner.map_color==Color("5fff2e"))
	assert(style.map_color==Color("2ebdff") and not style.map_name and style.map_icon)
	style.map_name = true
	style.map_icon = false
	style.show_mp = true
	style.hp_color = Color.BLUE
	style.name_color = Color.WHITE
	peer[18] = 4
	peer[19] = 8
	var changed:Dictionary = Headers.project(state,session,{},true)[1]
	assert(changed.color==Color.WHITE and changed.hp_color==Color.BLUE and changed.mp==50)
	var label:Dictionary = Radar.project(state,session,[],true,true).rows[0]
	assert(label.name=="Peer" and not label.sprite and label.color==Color("2ebdff"))
	style.map_name = false
	style.map_icon = true
	style.map_size = Vector2(24,40)
	style.show_mp = false
	var resized:Dictionary = Radar.project(state,session,[],true,true).rows[0]
	assert(resized.icon_size==Vector2(24,40) and not resized.name)
	assert(owner.map_size==Vector2(50,50))
	style.map_size = Vector2(50,50)
	style.name_color = teammate[1].color
	style.hp_color = teammate[1].hp_color
	session.duel_id = 12
	session.members.clear()
	session.pk_value = 7
	peer[11] = 0
	peer[16] = 25
	peer[34] = -1
	state.players[0].pos.x = 60
	background.update(session,true,399)
	var rows := Headers.project(state,session,{},true)
	assert(rows[0].pk=="PK 1" and rows[0].team=="Icon_Doitruong")
	assert(rows[1].hp==25 and rows[1].point.x==60 and rows[1].team=="Icon_Doivien")
	assert(rows[1].pk=="PK 3" and rows[1].color==Color(0.3443396,1,0.478243) and icon(state,session)=="Teammate Icon")
	background.update(session,true,400)
	rows = Headers.project(state,session,{},true)
	assert(rows[0].pk=="PK 4" and rows[1].pk=="" and rows[1].team=="")
	assert(rows[1].color==Headers.ENEMY and icon(state,session)=="Enemy Icon")
	session.duel_id = -1
	peer[10] = 3
	background.update(session,true,600)
	rows = Headers.project(state,session,{},true)
	assert(rows[1].color==Headers.DANGER and icon(state,session)=="Enemy Icon")
	background.remove(12)
	background.update(session,true,601)
	assert(icon(state,session)=="")
	background.update(session,false,801)
	assert(icon(state,session)=="Other Icon")
	assert(Headers.project(state,session,{},false)[1].color==Color(0.3443396,1,0.478243))
	# A cancelled spawn can lose its network row before there is a
	# visible player to remove. A reused id gets a new 200 ms interval.
	session.nearby.erase(12)
	background.update(session,false,802)
	assert(not background.samples.has(12))
	assert(style.map_size==Vector2.ZERO and not style.map_icon and style.map_color==Color.TRANSPARENT)
	assert(not style.show_mp and not style.map_name)
	assert(not background.remove(12))
	session.nearby[12] = peer
	peer[34] = 8
	peer[35] = 12
	peer[11] = 3
	background.update(session,false,803)
	assert(not background.samples[12].team)
	assert(not is_same(background.samples[12].display,style))
	assert(background.samples[12].display.name_color==Color("2effd9"))
	background.update(session,false,1003)
	assert(background.samples[12].team=="Icon_Doitruong" and background.samples[12].pk==3)
	session.nearby.erase(12)
	session.bot_headers[12] = peer
	background.update(session,false,1004)
	assert(not background.samples[12].team and background.samples[12].pk==0)
	background.update(session,false,1204)
	assert(background.samples[12].icon=="Other Icon" and not background.samples[12].team)
	# A bot carries a camp, but is absent from the roster of other players.
	# Enemy rendering uses camp even on a peaceful map, while automatic
	# targeting cannot use the bot's reported HP as a player record.
	session.camp = 1
	peer[51] = 2
	session.relation[10] = 0
	background.update(session,false,1404)
	assert(background.samples[12].kind=="enemy" and background.samples[12].icon=="Enemy Icon")
	assert(Headers.project(state,session,{},false)[1].color==Headers.ENEMY)
	assert(icon(state,session)=="Enemy Icon")
	var relations = preload("res://src/game/relations.gd")
	assert(not relations.attackable(session,12,true))
	assert(not relations.nearest_enemy(session,{12:{"hp":10,"point":Vector2.ONE}},Vector2.ZERO,true))
	for camp in [-1,1]:
		peer[51] = camp
		background.update(session,false,background.samples[12].next)
		assert(background.samples[12].kind=="" and background.samples[12].icon=="Other Icon")
	session.nearby[12] = peer
	background.update(session,false,1805)
	background.update(session,false,2005)
	assert(background.samples[12].team=="Icon_Doitruong" and background.samples[12].pk==3)
	session.bot_headers.clear()
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.update_player({"peer":12,"spawn":Vector2.ZERO,"direction":0,"speed":1,"sex":0,"hp":1,"name":"Peer"})
	game.creature_step(session,0)
	assert(game.background.samples.has(12))
	var visible:Dictionary = game.render({})
	assert(visible.role_status.has(12) and visible.role_status[12].team=="")
	# Header and terrain share the 200 ms coroutine even when a rendered
	# frame crosses the deadline after the header has already been sampled.
	game.terrain.side = 4
	game.terrain.zones.resize(16)
	game.terrain.zones[0] = 3
	var opacity = game.players[12].conditions.opacity
	var due:int = game.background.samples[12].next
	var offscreen := Rect2(100,100,20,20)
	opacity.next_sample = 0
	game.background.update(session,true,due-1)
	game.advance_players(0,Vector2.ZERO,offscreen)
	assert(opacity.alpha==1.0 and game.background.samples[12].pk==0)
	opacity.next_sample = due+10000
	game.background.update(session,true,due)
	game.advance_players(0,Vector2.ZERO,offscreen)
	assert(opacity.alpha==0.5 and game.background.samples[12].pk==3)
	# Effects sample CurrentAlpha on their own tick. A concealment packet
	# changes the limit, never the alpha already sampled by the character.
	var driver = preload("res://src/infra/network/driver/session.gd").new()
	driver.active = true
	driver.role_id = 11
	driver.peers[12] = {}
	var payload:PackedByteArray = driver.Proto.encode("g2_c_sprite_invisible_state_changed",{1:12,2:1})
	driver.ingest(preload("res://tests/social_wire.gd").frame(45023,payload))
	game.apply_motion(driver.take_motion())
	driver.free()
	game.magic.aura({1:12,3:70,5:-1,7:1},0,60)
	game.magic.complete(game.magic.take(),{"image":null,"frames":[1,2],"loop":true,"ground":false})
	assert(opacity.concealed and game.effect_frames(game.magic_points(),false,0.2,false)[0].tint.a==0.5)
	game.advance_players(0,Vector2.ZERO,offscreen)
	assert(opacity.alpha==0.5)
	game.background.update(session,true,due+200)
	game.advance_players(0,Vector2.ZERO,offscreen)
	assert(opacity.alpha==0.25)
	assert(game.effect_frames(game.magic_points(),false,0.199,false)[0].tint.a==0.5)
	assert(game.effect_frames(game.magic_points(),false,0.001,false)[0].tint.a==0.25)
	game.update_player({"peer":12,"leave":true})
	assert(not game.magic.auras.has(Vector2i(12,70)))
	assert(not game.background.samples.has(12))
	# A pending network row can predate the character. Do not hand a
	# replacement role its predecessor's combat colors, icon or deadline.
	game.background.update(session,true,due+201)
	game.background.update(session,true,due+401)
	assert(game.background.samples[12].pk==3)
	game.update_player({"peer":12,"spawn":Vector2.ZERO,"direction":0,"speed":1,"sex":0,"hp":1,"name":"New"})
	game.background.update(session,true,due+402)
	assert(game.background.samples[12].pk==0 and game.players[12].conditions.opacity.alpha==1.0)
	assert(not game.players[12].conditions.opacity.concealed)
	game.magic.aura({1:12,3:70,5:-1,7:1},0,60)
	assert(game.effect_frames(game.magic_points(),false,0.2,false)[0].tint.a==1.0)
	print("PASS concealment packet, independent effect sampling and character ID reuse")
	game.update_player({"peer":12,"leave":true})
	assert(not game.background.samples.has(12))
	game.session({"phase":"loading_region"})
	assert(game.background.samples.is_empty())
	game.free()
	preload("res://tests/actor_opacity.gd").run(preload("res://src/game/actors/opacity.gd"),preload("res://src/game/actors/resident_opacity.gd").new())
	preload("res://tests/radar.gd").run(root,Radar,preload("res://src/ui/radar.gd").new())
	preload("res://tests/role_headers.gd").run(root,Headers,preload("res://src/ui/role_headers.gd").new())
	print("PASS character background")
	quit()

func gear_timing():
	await process_frame
	var gate := preload("res://src/game/actors/character_wait.gd").new()
	gate.skip(0,10)
	assert(gate.take(10) and not gate.take(10))
	gate.skip(3,10)
	assert(not gate.take(12) and gate.take(13))
	gate.delay(0,100,15)
	assert(not gate.take(15,500) and gate.take(16,100))
	gate.delay(0.2,100,16)
	assert(not gate.take(17,299) and gate.take(18,300) and not gate.take(19,301))
	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.visuals = {"parts":{"MaleArmor":{"0":"base","1":"one","2":"two"},"FemaleArmor":{"0":"base","1":"one","2":"two"}}}
	game.items = {"11":{"ResMale":1,"ResFemale":1},"12":{"ResMale":2,"ResFemale":2}}
	game.update_suit()
	var spawn := {"peer":13,"spawn":Vector2.ZERO,"direction":0,"speed":1,"sex":0,"hp":10,"name":"P"}
	game.update_player(spawn)
	game.update_player({"peer":13,"gear":[0,0,0,0,0],"mounted":false})
	var local = game.leader_action
	var other = game.players[13].combat_pose
	# Both characters keep the same glow color while the wardrobe changes.
	var shine = game.sprites.shine
	var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	var hand := [0,sheet,[0,0,8,8,0,0],9]
	var palette := {"star":Color.WHITE,"threshold":1,"to":Color.GREEN}
	var scene := {"elapsed":0.0,"glow":palette,"outfit":[hand],
		"players":[{"id":13,"glow":palette,"parts":[hand]}]}
	shine.begin(scene)
	scene.elapsed = 1.0
	shine.begin(scene)
	for id in [0,13]:
		assert(shine.batch(id,hand,Vector2.ZERO,Color.WHITE))
	for action in [local,other]:
		action.play("FightStand",0,1)
		action.fight = 5.0
	for armor in [11,12]:
		game.appearance_changes[1] = {2:armor}
		game.update_suit()
		game.update_player({"peer":13,"gear":[armor,0,0,0,0],"mounted":false})
	for action in [local,other]:
		action.advance(0,true,false,false,false,0,0)
		assert(action.pose=="FightStand" and not action.resumed_stand)
	assert(game.suit.Armor=="two" and game.players[13].skin.Armor=="two")
	shine.begin(scene)
	for id in [0,13]:
		assert(shine.batch(id,hand,Vector2.ZERO,Color.WHITE))
	await process_frame
	for action in [local,other]:
		action.advance(0,true,false,false,false,0,0)
		assert(action.pose=="" and action.resumed_stand)
		action.play("FightStand",0,1)
	shine.begin(scene)
	for id in [0,13]:
		assert(not shine.batch(id,hand,Vector2.ZERO,Color.WHITE))
	scene.elapsed = 1.199
	shine.begin(scene)
	for id in [0,13]:
		assert(not shine.batch(id,hand,Vector2.ZERO,Color.WHITE))
	scene.elapsed = 1.2
	shine.begin(scene)
	for id in [0,13]:
		assert(shine.batch(id,hand,Vector2.ZERO,Color.WHITE))
	await process_frame
	for action in [local,other]:
		action.advance(0,true,false,false,false,0,0)
		assert(action.pose=="FightStand")
		action.advance(0,true,false,false,false,1,0)
		assert(action.pose=="")
	game.appearance_changes[1] = {2:11}
	game.update_suit()
	game.update_player({"peer":13,"gear":[11,0,0,0,0],"mounted":false})
	local.reset()
	game.update_player(spawn)
	await process_frame
	assert(not local.reload_wait and not game.players[13].combat_pose.reload_wait)
	game.free()
	print("PASS deferred equipment changes and direction resume")

func check_reuse():
	var headers := preload("res://src/ui/role_headers.gd").new()
	var radar := preload("res://src/ui/radar.gd").new()
	root.add_child(headers)
	root.add_child(radar)
	var background := Background.new()
	var state := {"hero":Vector2.ZERO,"focus":Vector2(500,300),"trial":{"actors":0},"title":"Me",
		"players":[{"id":12,"pos":Vector2(510,320)}],"display":[0,0,0,0,0,0,0],"vitals":{},
		"zoom":1.0,"role_status":background.samples}
	var peer := {1:12,2:"Peer",13:10,14:20,16:90,17:100}
	var session := {"phase":"playing","local_id":11,"role_extra":{},"nearby":{12:peer},
		"bot_headers":{},"members":{},"relation":{},"duel_id":-1,"hostile":{},
		"pk_value":0,"wealth":0,"chosen":-1,"riding":false,"residents":{},"gather_points":{},
		"npc_states":[],"monsters":{}}
	for now in [0,200,401,500,501,601,701]:
		if now==401:
			headers.show_chat(12,"Before",now)
			peer[17] = 0
			session.bot_headers[12] = peer
		if now==501:
			var retired:int = background.samples[12].serial
			assert(background.remove(12)==retired and not background.remove(12))
			session.nearby.erase(12)
		background.update(session,true,now)
		headers.update_rows(Headers.project(state,session,{},true),{},1,now)
		radar.refresh(Radar.project(state,session,[],true,true),{},{},{},1,now)
		if now==500:
			assert(radar.rows.filter(func(row):return row.key=="r12").size()==1)
			assert(headers.bubbles.has(12) and headers.active[12].hp==90 and radar.active.r12.start==0)
		if now==501:
			assert(not headers.bubbles.has(12) and headers.active[12].start==501)
			assert(radar.active.r12.start==501 and not headers.rows)
	assert(headers.rows.size()==1 and headers.rows[0].hp==0 and radar.active.r12.start==501)
	headers.free()
	radar.free()
	print("PASS same-frame ID replacement clears HP, speech and marker lifetime")

func activation():
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	var peer := {1:12,2:"Peer",13:10,14:20,16:90,17:100}
	var session := {"phase":"playing","local_id":11,"role_extra":{},"nearby":{12:peer},
		"bot_headers":{},"members":{},"relation":{},"duel_id":-1,"hostile":{},
		"pk_value":0,"wealth":0,"chosen":-1,"riding":false,"residents":{},"gather_points":{},
		"npc_states":[],"monsters":{},"steering":[]}
	var state := {"hero":Vector2.ZERO,"focus":Vector2(500,300),"trial":{"actors":0},"title":"Me",
		"players":[],"display":[0,0,0,0,0,0,0],"vitals":{},"zoom":1.0,"role_status":game.background.samples}
	var spawn := {"peer":12,"spawn":Vector2(10,20),"direction":0,"speed":1,"sex":0,"hp":90,"name":"P","role_record":peer}
	game.creature_step(session,0)
	assert(not game.background.samples.has(12) and not Radar.project(state,session,[],true,true).tasks.has("r12"))
	state.players = [{"id":12,"pos":Vector2(510,320)}]
	for n in 6:
		game.update_player(spawn)
		game.creature_step(session,0)
		var fresh := n<5
		assert(Headers.project(state,session,{},true).size()==(2 if fresh else 1))
		assert(Radar.project(state,session,[],true,true).tasks.has("r12")==fresh)
		if not fresh:
			var first:int = game.background.samples[12].serial
			game.update_player(spawn)
			game.creature_step(session,0)
			assert(game.background.samples[12].serial!=first and game.players[12].hp==90)
			assert(Headers.project(state,session,{},true).size()==1)
		await process_frame
		game.creature_step(session,0)
		assert(Headers.project(state,session,{},true).size()==2)
		game.update_player({"peer":12,"leave":true})
		game.creature_step(session,0)
		assert(not game.background.samples.has(12))
	session.nearby.clear()
	session.bot_headers[12] = peer
	game.update_player(spawn)
	game.creature_step(session,0)
	assert(Headers.project(state,session,{},true).size()==2)
	game.session({"phase":"loading_region"})
	game.creature_step(session,0)
	assert(not Headers.project(state,session,{},true) and not Radar.project(state,session,[],true,true).tasks.has("self"))
	await process_frame
	game.creature_step(session,0)
	assert(Headers.project(state,session,{},true).size()==1 and Radar.project(state,session,[],true,true).tasks.has("self"))
	game.free()
	print("PASS character first activation, returned slot delay and retired bot")

func check_role_slots():
	var background = Background.new()
	var session := {"local_id":1,"role_extra":{},"nearby":{},"bot_headers":{}}
	for i in range(2,7):
		session.nearby[i] = {}
	background.update(session,false,0)
	var first = background.samples[4].display
	first.name_color = Color.BLACK
	first.hp_color = Color.BLACK
	first.show_mp = true
	first.map_name = true
	session.nearby.erase(4)
	session.nearby.erase(2)
	assert(background.remove(4) and not background.remove(4))
	assert(background.remove(2))
	session.nearby[7] = {}
	session.bot_headers[8] = {}
	background.update(session,false,1)
	assert(is_same(first,background.samples[7].display))
	assert(first.name_color==Color("2effd9") and first.hp_color==Color("2eff5f"))
	assert(not first.show_mp and not first.map_name and first.map_icon and first.map_size==Vector2(50,50))
	assert(background.samples[7].has("activation") and not background.samples[8].has("activation"))
	for i in range(9,1006):
		session.nearby[i] = {}
	background.update(session,false,2)
	assert(background.samples.size()==1002 and not background.samples.has(1005))
	assert(session.nearby.size()==1001)
	session.nearby.erase(3)
	background.update(session,false,3)
	background.update(session,false,4)
	assert(not background.samples.has(3) and background.samples[1005].has("activation"))
	background.reset()
	assert(not background.samples)
	print("PASS character header FIFO, duplicate return, color reset and full-group replacement")

# Presentation waits on frame time, independent of the capped movement step.
func check_glow_clock():
	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.armed = false
	game.clips = {"FreeNormalStand":{"count":10,"period":100}}
	game.base_clips = game.clips
	game.tables = {"maps":{"6":{"Name":"Test"}}}
	var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	var hand := [0,sheet,[0,0,8,8,0,0],9]
	var style := {"star":Color.WHITE,"threshold":1,"to":Color.GREEN}
	var glow = game.sprites.shine
	for interval in [1.0/60.0,0.2,0.199]:
		glow.clear()
		for i in (13 if interval<0.1 else 2):
			game.advance(interval if i else 0.0,{"actors":0},0)
			game.state.outfit = [hand]
			game.state.glow = style
			glow.begin(game.state)
			var mesh = glow.batch(0,hand,Vector2.ZERO,Color.WHITE)
			assert((mesh!=null)==(interval*i>=0.2),"glow interval %f frame %d"%[interval,i])
	game.free()
	print("PASS hand glow at 200 ms including slow frames and 60 Hz accumulation")
