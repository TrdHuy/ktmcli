extends SceneTree

const Core = preload("res://game/battle_core.gd")
const Timing = preload("res://game/actors/skill_timing.gd")
const Target = preload("res://game/auto_target.gd")
const Hunt = preload("res://game/hunt.gd")
const Fixtures = preload("res://tests/auto_target.gd")

func _initialize():
	await process_frame
	assert((Core.bridge()!=null)==(Core.mode!="script"))
	var oracle := "--oracle" in OS.get_cmdline_user_args()
	timers(oracle)
	targets(oracle)
	Fixtures.check_ties(Target)
	hunting()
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
	data.monsters.clear()
	data.nearby.clear()
	for id in range(1,27):
		actors[id] = {"point":Vector2(10,0),"hp":5}
		data.nearby[id] = {4:2,10:3}
		if id>=14:
			var selected := Target.search(data,actors,Vector2.ZERO,true,factions,45,true,true,0,{1:true},-1)
			assert(selected==(2 if id<=16 else id-2))
			if oracle:
				print("tie ",id," ",selected)
	# Mono sorts every valid enemy, then applies predicates and the radius.
	# At 17 equal keys the first four IDs become 1,15,14,13.
	for id in range(18,27):
		actors.erase(id)
	assert(Target.search(data,actors,Vector2.ZERO,true,factions,-1,true,true,0,{},1)==15)
	assert(Target.search(data,actors,Vector2.ZERO,true,factions,45,true,true,0,{1:true},15)==14)
	actors[15].point.x = 10.5
	assert(Target.search(data,actors,Vector2.ZERO,true,factions,10,true,true,0,{1:true},-1)==14)
	assert(Target.search(data,actors,Vector2.ZERO,true,factions,11,true,true,0,{1:true},-1)==15)
	actors[17].dead = true
	assert(Target.search(data,actors,Vector2.ZERO,true,factions,45,true,true,0,{1:true},-1)==2)
	# A valid monster participates in the sort even in player-only search.
	data.monsters[101] = Fixtures.mob(10,5,0)
	assert(Target.search(data,actors,Vector2.ZERO,true,factions,45,true,true,0,{1:true},-1)==15)

	# Recursion boundaries and truncated differences (Unity Mono oracle).
	data.monsters.clear()
	actors.clear()
	data.nearby.clear()
	var ignored := {}
	var expected := {2:2,3:2,4:2,8:8,16:14,17:17,18:14,32:23,33:23,64:23,65:47,129:71,257:122}
	for id in range(1,258):
		actors[id] = {"point":Vector2(((id*53+13)%41)/4.0,0),"hp":5}
		data.nearby[id] = {4:2,10:3}
		if id%3!=2:
			ignored[id] = true
		if expected.has(id):
			var choice := Target.search(data,actors,Vector2.ZERO,true,factions,-1,true,true,0,ignored,-1)
			assert(choice==expected[id])
			if oracle:
				print("mix ",id," ",choice)

	# The hunt predicate and the farm type filter are also post-sort.
	for id in range(1,18):
		data.monsters[id] = Fixtures.mob(10,5,3 if id==1 else 0,25 if id==1 else 23)
	assert(Target.search(data,{},Vector2.ZERO,false,{},45,false,false,23,{},-1)==15)
	data.auto_config[3][6] = true
	assert(Target.search(data,{},Vector2.ZERO,false,{},45,false,false,0,{},-1)==15)

func hunting():
	var quest := {"type":"monster","id":454}
	var session := {"camp":1,"monsters":{
		4:Fixtures.mob(50,100,0,454),5:Fixtures.mob(80,100,0,454),6:Fixtures.mob(10,100,0,122)}}
	for row in session.monsters.values():
		row[12] = 2
	var hunt := Hunt.new()
	assert(hunt.tick(0,false,quest,session,Vector2.ZERO,true).is_empty())
	assert(hunt.tick(0,false,{"type":"gather"},session,Vector2.ZERO,false).is_empty())
	assert(hunt.tick(0,false,quest,session,Vector2.ZERO,false).attack==4)
	hunt.path_failed(4)
	assert(hunt.tick(199,false,quest,session,Vector2.ZERO,false).is_empty())
	session.monsters[4][9] = 99
	assert(hunt.tick(200,false,quest,session,Vector2.ZERO,false).attack==4)
	hunt.path_failed(4)
	assert(hunt.tick(400,false,quest,session,Vector2.ZERO,false,false,-1,88,22).attack==5)
	assert(hunt.ignored.has(4))
	assert(hunt.tick(5400,false,quest,session,Vector2.ONE,false,true).attack==5)
	session.monsters[5][9] = 50
	assert(hunt.tick(5600,false,quest,session,Vector2.ONE,false).attack==5)
	assert(hunt.ignored.is_empty())
	assert(hunt.tick(10600,false,quest,session,Vector2.ONE,false).attack==4)
	assert(hunt.replace_target(10700,session,454,Vector2.ONE)==5)
	assert(hunt.tick(10800,true,quest,session,Vector2.ONE,true).stop)
	assert(hunt.tick(11799,false,quest,session,Vector2.ONE,false).is_empty())
	assert(hunt.tick(11800,false,{},session,Vector2.ONE,true).report)
	assert(hunt.assigned==-1 and hunt.previous==Vector2.INF and hunt.report_at==-1)
	session.creatures = {5:{"point":Vector2(5,0)}}
	assert(hunt.tick(12000,false,quest,session,Vector2.ZERO,false).attack==5)
	for i in range(1,101):
		assert(hunt.tick(12000+i*200,false,quest,session,Vector2.ZERO,false,true).attack==5)
	assert(hunt.tick(32200,false,quest,session,Vector2.ZERO,false,true).attack==4)
	hunt.clear()
	assert(hunt.tick(32400,false,quest,session,Vector2.ZERO,false).attack==5)
	session.monsters.erase(4)
	assert(hunt.replace_target(32500,session,454,Vector2.ZERO)==-1)
