extends SceneTree

const Field = preload("res://game/field.gd")

func _initialize():
	verify.call_deferred()

func verify():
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
