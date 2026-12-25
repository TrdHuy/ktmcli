extends SceneTree

const Field = preload("res://src/game/field.gd")
const Driver = preload("res://src/infra/network/driver/session.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")
const Wire = preload("res://tests/social_wire.gd")
const Spells = preload("res://src/game/spells.gd")
const STUN := {2:6,3:2.0,4:1}
const CLEAR := {2:6,3:0.0,4:0}
var game := Field.new()
var d := Driver.new()

func _initialize():
	verify.call_deferred()

func fire(order:Array):
	var bytes := PackedByteArray()
	for skill in order:
		for actor in [9,12]:
			var row := {1:actor,2:skill%8,3:skill,4:100,5:100,6:true}
			bytes.append_array(Wire.frame(45010,Proto.encode("g2_c_use_skill",row)))
	d.ingest(bytes)
	var events := d.take_skill_events()
	assert(events.size()==order.size()*2)
	game.receive_casts({"local_id":9,"skill_events":events,"casts":d.take_casts(),"hits":[],"rate":60})

func step(dt:float):
	game.conditions.advance(dt)
	game.step(dt)
	game.advance_players(dt,Vector2.ZERO,Rect2())

func state(row:Dictionary):
	game.apply_motion([{"condition":row},{"peer":12,"condition":row}])

func health(hp:int):
	game.alive = hp>0
	game.apply_motion([{"peer":12,"hp":hp}])

func verify():
	root.add_child(game)
	game.online = true
	game.alive = true
	game.frozen = true
	game.clips = {"MeleeWCut":{"count":4,"period":100}}
	game.update_player({"peer":12,"spawn":Vector2(100,100),"direction":0,"speed":20,"sex":0,"hp":100,"name":"Peer"})
	d.active = true
	d.role_id = 9
	d.character = {1:9}
	var attack := {"CastEffectID":0,"MaleCastSound":"","FemaleCastSound":"","CastActionID":9,"FixedAttackActionCount":3}
	var magic := attack.duplicate()
	magic.CastActionID = 11
	game.spells = Spells.new({"skills":{"42":attack,"43":magic}})
	var actors := [game.leader_action,game.players[12].combat_pose]
	fire([42,43,42])
	step(0.125)
	for actor in actors:
		assert(actor.pose=="CritAttack" and actor.hits==3 and actor.elapsed==0.125)
	state(STUN)
	step(0.125)
	fire([42,43])
	step(1.0)
	for actor in actors:
		assert(actor.pose=="CritAttack" and actor.elapsed==0.125)
	state(CLEAR)
	step(0.1)
	for actor in actors:
		assert(actor.pose=="Magic" and actor.hits==1 and actor.elapsed==0 and actor.fight==10)
	step(0.7)
	for actor in actors:
		assert(actor.pose=="FightStand")
	state(STUN)
	fire([43,42])
	health(0)
	step(0.25)
	fire([42])
	for actor in actors:
		assert(actor.pose=="Die" and actor.dead)
	health(100)
	state(CLEAR)
	fire([43])
	step(0.125)
	for actor in actors:
		assert(not actor.dead and actor.pose=="Magic" and actor.elapsed==0.125)
	health(0)
	health(100)
	step(0.1)
	for actor in actors:
		assert(not actor.pose and not actor.dead)
	state(STUN)
	fire([42,43])
	state({2:2,3:0.5,4:1})
	step(0.125)
	step(0.5)
	state(CLEAR)
	step(0.125)
	for actor in actors:
		assert(actor.pose=="Wound" and actor.elapsed==0)
	step(0.5)
	for actor in actors:
		assert(not actor.pose)
	state(STUN)
	fire([42])
	state(CLEAR)
	fire([43])
	step(0.125)
	for actor in actors:
		assert(actor.pose=="Magic" and actor.elapsed==0.125 and actor.hits==1)
	health(0)
	health(100)
	step(0.1)
	state({2:2,3:0.25,4:1})
	step(0.0625)
	# A repeated status cannot restart the current action. The old action
	# completes, then a still-live status requests a fresh wound next frame.
	state({2:2,3:0.5,4:1})
	step(0.125)
	for actor in actors:
		assert(actor.pose=="Wound" and actor.duration==0.25 and actor.elapsed==0.125)
	step(0.125)
	for actor in actors:
		assert(not actor.pose)
	step(0.0625)
	for actor in actors:
		assert(actor.pose=="Wound" and actor.duration==0.5 and actor.elapsed==0)
	state({2:2,4:0})
	step(0.125)
	state(STUN)
	step(0.125)
	state(CLEAR)
	step(0.125)
	for actor in actors:
		assert(not actor.pose)
	state(STUN)
	state({2:2,3:0.25,4:1})
	step(0.125)
	state({2:2,3:0.5,4:1})
	step(0.125)
	state(CLEAR)
	step(0.125)
	for actor in actors:
		assert(actor.pose=="Wound" and actor.duration==0.5 and actor.elapsed==0)
	d.free()
	game.free()
	print("PASS sprite queue")
	quit()
