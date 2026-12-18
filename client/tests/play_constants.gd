extends RefCounted

static func check(root,settings:Dictionary,fee:String,guild,offline,warehouse,radar,travel,actor,monster):
	assert(warehouse.CAPACITY==settings.PortableBagMaxItems)
	var panel = guild.new()
	root.add_child(panel)
	panel.receive({"create":true})
	assert(panel.summary.text.ends_with(fee+" Bạc"))
	panel.free()
	var screen = offline.new()
	root.add_child(screen)
	screen.display("disconnected")
	screen._process(settings.AutoQuitGameWhenDisconnectedAfter)
	assert(screen.timer.text.ends_with("0:00") and screen.events.is_empty())
	screen._process(1.0)
	assert(screen.events==[{"op":"exit_game"}])
	screen.free()

	var seat = travel.new()
	seat.seated = true
	seat.sample([[0],[1],[2],[3]],"sit")
	assert(is_equal_approx(seat.next_frame*4,settings.SitActionTime))
	var player = actor.new()
	player.fight = 2
	player.advance(0,true,false,false,false,0,0.0)
	assert(player.pose=="FightStand" and player.duration==settings.StandActionTime)
	player.advance(0,false,false,false,false,0,0.0)
	assert(player.pose=="Die" and player.duration==settings.DieActionTime)
	var unit = monster.new()
	for action in ["normalstand1","fightstand","die"]:
		unit.bind("test/code/"+action,0,{},0)
		assert(unit.period==(settings.DieActionTime if action=="die" else settings.StandActionTime))

	var scene := {"hero":Vector2.ZERO,"focus":Vector2.ZERO,"trial":{"actors":0},"players":[]}
	var session := {"phase":"playing","residents":{1:{1:1,2:2,3:"",5:0,6:0,9:true}},
		"gather_points":{2:{1:2,4:0,5:0}},"npc_states":[],"monsters":{3:{1:3,6:0,7:0,9:1}},
		"nearby":{},"bot_headers":{},"duel_id":7,"members":{6:{}},"hostile":{},"relation":{}}
	for id in [5,6,7]:
		session.nearby[id] = {13:0,14:0}
	var icons := {}
	for marker in radar.project(scene,session,[[4,"",0,0]],true,true).rows:
		icons[marker.key] = marker.sprite
	assert(icons=={"self":settings.MinimapLeaderIconSpriteName,"n1":settings.MinimapNPCIconSpriteName,
		"g2":settings.MinimapGrowPointIconSpriteName,"m3":settings.MinimapMonsterIconSpriteName,
		"p4":settings.MinimapTeleportIconSpriteName,"r5":settings.MinimapOtherRoleIconSpriteName,
		"r6":settings.MinimapTeammateRoleIconSpriteName,"r7":settings.MinimapEnemyRoleIconSpriteName})
	print("PASS guild fee, portable storage, disconnect deadline, action durations and eight minimap markers")
