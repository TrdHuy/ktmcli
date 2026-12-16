extends SceneTree

const Core = preload("res://game/battle_core.gd")
const Timing = preload("res://game/actors/skill_timing.gd")
const Target = preload("res://game/auto_target.gd")
const Fixtures = preload("res://tests/auto_target.gd")

func _initialize():
	await process_frame
	assert((Core.bridge()!=null)==(Core.mode!="script"))
	var oracle := "--oracle" in OS.get_cmdline_user_args()
	timers(oracle)
	targets(oracle)
	Fixtures.run(root,Target,preload("res://game/hunt.gd"),preload("res://game/field.gd"),
		preload("res://game/spells.gd"),preload("res://infra/network/driver/session.gd"))
	assert(Core.mismatches==0)
	print("PASS battle ",Core.mode)
	quit()

func timers(oracle:bool):
	var timing := Timing.new()
	assert(timing.ready(0))
	timing.confirm({"CastActionID":9},1000)
	for n in range(-1,102):
		timing.update({"attack_speed":n},{})
		var edge:int = Timing.attack_windows[clampi(n,0,100)]
		assert(not timing.ready(999+edge) and timing.ready(1000+edge))
		if oracle:
			print("window ",n," ",edge)
	timing.update({"attack_speed":0,"cast_speed":100,"faction":1,"route":2},
		{"1":{"Subs":{"2":{"IsPhysical":false}}}})
	assert(timing.action_end==1700 and timing.ready(1200))
	timing.confirm({"CastActionID":11,"IsSkillNoAddAttackSpeedCooldown":true},1150)
	assert(timing.action_end==1350 and not timing.ready(1249) and timing.ready(1250))
	timing.confirm({"CastActionID":9,"IsPhysical":false,"FixedAttackActionCount":1},1250)
	assert(timing.action_end==1950 and timing.regular==1250 and timing.independent==1150)

func targets(oracle:bool):
	var data := Fixtures.state()
	var actors := Fixtures.people()
	var factions := {"1":{"Elemental":1},"2":{"Elemental":2},"3":{"Elemental":3}}
	var target := Target.new()
	for flags in 4:
		data.auto_config[1][9] = (flags&1)!=0
		data.auto_config[1][10] = (flags&2)!=0
		var choice := target.find(data,actors,Vector2.ZERO,true,factions,true,45)
		var fallback := target.find(data,actors,Vector2.ZERO,true,factions,true,-1)
		assert(choice==[3,3,4,4][flags] and fallback==3)
		if oracle:
			print("priority ",flags," ",choice," ",fallback)
	data.auto_config[1][9] = false
	data.auto_config[1][10] = false
	actors.clear()
	data.nearby.clear()
	for id in range(1,27):
		actors[id] = {"point":Vector2(10,0),"hp":5}
		data.nearby[id] = {4:2,10:3}
		if id>=14:
			var selected := Target.search(data,actors,Vector2.ZERO,true,factions,45,true,true,0,{1:true},-1)
			assert(selected>1 and selected<=id)
			if oracle:
				print("tie ",id," ",selected)
