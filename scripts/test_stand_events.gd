extends SceneTree

const Field = preload("res://src/game/field.gd")
const Spells = preload("res://src/game/spells.gd")
const Motion = preload("res://src/game/motion.gd")
const STUN := {"monster":42,"condition":{2:6,3:2.0,4:1}}
const CLEAR := {"monster":42,"condition":{2:6,3:0.0,4:0}}
const HIT := {"monster":42,"spell":22,"special":false,"point":Vector2(50,100),"direction":3,"speed":0}
const WOUND := {"monster":42,"condition":{2:2,3:0.5,4:1}}
const SPAWN := {6:50,7:100,8:0,9:20,10:20,11:10,13:10}

func _initialize():
	verify.call_deferred()

func verify():
	verify_fallen()
	verify_hurt()
	var scene := Field.new()
	root.add_child(scene)
	scene.spells = Spells.new({"skills":{"22":{"FixedAttackActionCount":2,"IsSkillNoAddAttackSpeedCooldown":false}}})
	var data := {"monsters":{42:SPAWN.duplicate()},"steering":[]}
	scene.creature_step(data,0)
	var unit:Dictionary = scene.creatures[42]
	assert(unit.action=="fightstand")
	scene.creature_step(data,0.5)
	assert(unit.action=="normalstand1")
	data.steering = [HIT]
	scene.creature_step(data,0.125)
	assert(unit.action=="attack1" and unit.attack_count==2)
	data.steering = [STUN]
	scene.creature_step(data,0.5)
	data.steering = [CLEAR]
	scene.creature_step(data,0.125)
	assert(unit.action=="fightstand")
	data.steering = [STUN,HIT,HIT.merged({"special":true},true)]
	scene.creature_step(data,0.25)
	assert(unit.action=="fightstand")
	data.steering = [CLEAR]
	scene.creature_step(data,0.125)
	assert(unit.action=="attack2" and unit.left==0.7)
	# A stop updates the coordinate without breaking an unfinished attack.
	data.steering = [{"monster":42,"stop":Vector2(54,100),"direction":1}]
	scene.creature_step(data,0.125)
	assert(unit.point==Vector2(54,100) and unit.action=="attack2")
	assert(is_equal_approx(unit.left,0.575))
	data.steering = [STUN,HIT,WOUND]
	scene.creature_step(data,0.125)
	data.steering = [CLEAR]
	scene.creature_step(data,0.125)
	assert(unit.action=="wound")
	data.steering = [STUN,HIT,{"monster":42,"condition":{2:21,3:0.2,4:1}}]
	scene.creature_step(data,0)
	scene.magic.aura({1:42,3:99,4:1000,5:250,7:1},1000,60)
	scene.magic.complete(scene.magic.take(),{"frames":[Rect2i(0,0,2,2)],"image":null,"ground":false,"loop":true})
	data.monsters[42][9] = 0
	scene.creature_step(data,0)
	assert(not scene.creatures and scene.fallen.has(42))
	# Dead sprites stop refreshing series effects. Keep the last tint until respawn.
	data.steering = []
	scene.creature_step(data,0.4)
	assert(scene.fallen[42].tint==Color("149900"))
	# Keep the attached effect until destruction. Projectiles must not
	# start homing on a dead monster just because it still has an aura.
	var points := scene.magic_points()
	var frames := scene.effect_frames(points,false,0.4,false)
	assert(frames.size()==1 and frames[0].point==scene.fallen[42].point)
	assert(not points.has(42) and scene.magic.auras.has(Vector2i(42,99)))
	data.monsters[42][9] = 20
	scene.creature_step(data,0)
	assert(not scene.magic.auras.has(Vector2i(42,99)))
	assert(scene.creatures[42].action=="fightstand" and not scene.creatures[42].conditions.active)
	scene.update_player({"peer":8,"spawn":Vector2(50,100),"direction":0,"speed":10,"sex":0,"hp":100,"name":"Peer"})
	scene.update_player({"peer":8,"condition":{2:5,3:0.2,4:1}})
	scene.advance_players(0.0,Vector2.ZERO,Rect2())
	scene.update_player({"peer":8,"hp":0})
	scene.advance_players(0.4,Vector2.ZERO,Rect2())
	assert(scene.players[8].conditions.tint()==Color("ffa229"))
	for id in [7,8,9]:
		scene.update_player({"peer":id,"spawn":Vector2(50,100),"direction":0,"speed":10,"sex":0,"hp":100,"name":"Peer"})
	assert(scene.players[8].conditions.tint()==Color.WHITE)
	scene.players[8].mounted = true
	scene.players[9].motion.path = [Vector2(65,100)]
	scene.advance_players(0.1,Vector2.ZERO,Rect2())
	assert(scene.players[7].combat_pose.pose=="FightStand")
	assert(not scene.players[8].combat_pose.pose and not scene.players[9].combat_pose.pose)
	scene.advance_players(0.4,Vector2.ZERO,Rect2())
	assert(not scene.players[7].combat_pose.pose)
	# The displayed integer coordinate can repeat while interpolation continues.
	scene.online = true
	scene.alive = true
	scene.speed = 1
	scene.hero = Vector2(50,100)
	scene.motion.path = [Vector2(100,100)]
	scene.players[7].speed = 1
	scene.players[7].motion.path = scene.motion.path.duplicate()
	data.monsters[42][13] = 1
	scene.creatures[42].motion.path = scene.motion.path.duplicate()
	scene.advance_players(0.01,Vector2.ZERO,Rect2())
	scene.creature_step(data,0.01)
	scene.step(0.01)
	assert(scene.hero==Vector2(50,100) and scene.action.ends_with("Run"))
	assert(scene.creatures[42].action=="normalrun" and not scene.players[7].combat_pose.pose)
	scene.free()
	print("PASS stand events")
	quit()

func verify_hurt():
	var scene := Field.new()
	root.add_child(scene)
	var data := {"monsters":{42:SPAWN.duplicate()},"steering":[]}
	scene.creature_step(data,0.5)
	var unit:Dictionary = scene.creatures[42]
	var remove := {"monster":42,"condition":{2:2,4:0}}
	# A status removed or expired before the frame must not start a wound.
	data.steering = [WOUND,remove]
	scene.creature_step(data,0.05)
	assert(unit.action=="normalstand1")
	data.steering = [WOUND]
	scene.creature_step(data,0.125)
	assert(unit.action=="wound" and unit.left==0.5)
	var serial:int = unit.animation_serial
	# Refresh counts from now, without restarting an already visible wound.
	scene.creature_step(data,0.125)
	assert(unit.animation_serial==serial and unit.left==0.375)
	data.steering = [remove]
	scene.creature_step(data,0.125)
	assert(unit.left==0.25 and unit.action=="wound")
	data.steering = []
	scene.creature_step(data,0.25)
	assert(unit.action=="normalstand1")
	data.steering = [{"monster":42,"condition":{2:2,3:0.05,4:1}}]
	scene.creature_step(data,0.1)
	assert(unit.action=="normalstand1" and unit.animation_serial==serial)
	scene.free()
	print("PASS monster wound expiry, removal and refresh")

func verify_fallen():
	var scene := Field.new()
	root.add_child(scene)
	var data := {"monsters":{42:SPAWN.duplicate()},"steering":[]}
	# HP <= 0 returns before the 3 s cleanup check. Leaving the scene,
	# reloading the same ID and revival all end the last frame instead.
	for change in ["leave","reload","revive"]:
		data.monsters[42] = SPAWN.duplicate()
		data.population = {}
		scene.creature_step(data,0)
		assert(scene.creatures.has(42) and not scene.fallen)
		data.monsters[42][9] = 0
		scene.creature_step(data,0)
		for delay in [2.999,0.001,0.001,57.0]:
			scene.creature_step(data,delay)
			assert(scene.fallen.has(42) and scene.fallen[42].phase==1.0)
			assert(not scene.creatures and not scene.magic_points().has(42))
		if change=="leave":
			data.monsters.erase(42)
		else:
			data.monsters[42] = SPAWN.duplicate()
			data.monsters[42][6] = 100
			if change=="reload":
				data.population = {"inserted":42}
		scene.creature_step(data,0)
		assert(not scene.fallen)
		if change=="leave":
			assert(not scene.creatures)
		else:
			assert(scene.creatures[42].point==Vector2(100,100))
	scene.free()
	print("PASS fallen monster lifetime, removal, reuse and revival")
