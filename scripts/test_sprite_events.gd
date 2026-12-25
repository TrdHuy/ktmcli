extends SceneTree

const Field = preload("res://src/game/field.gd")

func _initialize():
	verify.call_deferred()

func check_other_actions():
	var game := Field.new()
	root.add_child(game)
	game.local_actor = 54
	game.alive = false
	game.queue_other_action(54,{"start":1},{"finish":1})
	game.queue_other_action(54,{"start":2},{"finish":2})
	game.players[55] = {"hp":1}
	game.queue_other_action(55,{"start":3})
	var actions = game.other_actions[54]
	game.tick_other_actions()
	assert(game.other_actions[55].drain()==[{"start":3}])
	assert(actions.drain().is_empty())
	game.alive = true
	game.tick_other_actions()
	game.tick_other_actions()
	assert(actions.drain()==[{"start":1}])
	actions.completed = true
	game.tick_other_actions()
	actions.completed = true
	game.tick_other_actions()
	assert(actions.drain()==[{"finish":1},{"start":2}])
	game.queue_other_action(54,{})
	game.tick_other_actions()
	assert(actions.drain()==[{"finish":2}])
	game.players.erase(55)
	game.tick_other_actions()
	assert(not game.other_actions.has(55))
	game.free()

func verify():
	check_other_actions()
	assert(check_forced_walk())
	var f := Field.new()
	root.add_child(f)
	f.online = true
	f.alive = true
	f.frozen = true
	var attack = f.leader_action
	attack.cast({"CastActionID":9},false,2,0,0,false)
	f.step(0.125)
	assert(attack.pose=="NormalAttack")
	f.conditions.active[Field.Conditions.STUN] = 1.0
	f.step(0.25)
	f.step(0.5)
	assert(attack.pose=="NormalAttack" and attack.elapsed==0.125)
	f.conditions.active.clear()
	f.step(0.0625)
	assert(attack.pose=="NormalAttack")
	f.step(0.0625)
	assert(attack.pose=="FightStand")
	f.conditions.active[Field.Conditions.STUN] = 1.0
	f.alive = false
	f.step(0.1)
	assert(attack.dead and attack.pose=="Die")
	f.alive = true
	f.conditions.active.clear()
	f.step(0.1)
	assert(not attack.dead and attack.pose=="")
	f.update_player({"peer":12,"spawn":Vector2(100,100),"direction":0,"speed":20,"sex":0,"hp":100,"name":"Peer"})
	var peer = f.players[12]
	var cast = peer.combat_pose
	cast.cast({"CastActionID":11},false,3,0,0,false)
	f.advance_players(0.125,Vector2.ZERO,Rect2())
	f.apply_motion([{"peer":12,"condition":{2:Field.Conditions.STUN,3:1.0,4:1}}])
	f.advance_players(0.75,Vector2.ZERO,Rect2())
	assert(cast.pose=="Magic" and cast.elapsed==0.125)
	peer.motion.path = [Vector2(110,100)]
	f.update_player({"peer":12,"hp":0})
	f.advance_players(0.1,Vector2.ZERO,Rect2())
	assert(not peer.motion.path and cast.pose=="Die" and cast.dead)
	f.update_player({"peer":12,"hp":100})
	f.advance_players(0.2,Vector2.ZERO,Rect2())
	assert(not cast.dead and not cast.pose)
	f.free()
	print("PASS sprite events")
	quit()

func check_forced_walk() -> bool:
	const Driver = preload("res://src/infra/network/driver/session.gd")
	const Packets = preload("res://tests/social_wire.gd")
	var driver := Driver.new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,16:100}
	var game := Field.new()
	root.add_child(game)
	game.online = true
	game.armed = false
	game.alive = true
	game.hero = Vector2(100,100)
	game.speed = 10
	game.pad.intent = Vector2.LEFT
	var walk := Packets.frame(107,Driver.Proto.encode("sprite_notify_other_move_data",{1:9,2:100,3:100,4:175,5:100,6:"100_100|175_100",7:2}))
	var confuse := Packets.frame(45021,Driver.Proto.encode("g2_c_sprite_series_state",{1:9,2:13,3:3.0,4:1}))
	driver.ingest(confuse+walk)
	game.apply_motion(driver.take_motion())
	assert(game.conditions.move_allowed() and not game.conditions.steer_allowed())
	assert(game.motion.walking and game.motion.path==[Vector2(175,100)])
	game.step(0.2)
	assert(game.hero==Vector2(115,100) and game.action=="FreeWalk")
	assert(not game.take_movement() and not game.motion.held)
	game.step(0.8)
	assert(game.hero==Vector2(175,100) and not game.motion.path)
	game.step(0.1)
	assert(not game.take_movement() and not game.motion.held and game.hero==Vector2(175,100))
	# An immobilizing state interrupts the forced route too.
	driver.ingest(walk+Packets.frame(45021,Driver.Proto.encode("g2_c_sprite_series_state",{1:9,2:6,3:2.0,4:1})))
	game.apply_motion(driver.take_motion())
	assert(not game.conditions.move_allowed() and not game.motion.path)
	driver.ingest(Packets.frame(45021,Driver.Proto.encode("g2_c_sprite_series_state",{1:9,2:6,3:0.0,4:1})))
	game.apply_motion(driver.take_motion())
	assert(game.conditions.move_allowed() and not game.conditions.steer_allowed())
	game.conditions.advance(3.0)
	assert(game.conditions.steer_allowed())
	game.free()
	driver.free()
	return true
