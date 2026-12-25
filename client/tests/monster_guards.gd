extends RefCounted

static func run(root,Field,Spells):
	var scene = Field.new()
	root.add_child(scene)
	scene.spells = Spells.new({"skills":{"22":{"FixedAttackActionCount":2,"IsSkillNoAddAttackSpeedCooldown":false}}})
	scene.state = {"area":Rect2(0,0,500,500),"origin":Vector2(0,450),"players":[]}
	var crowd = scene.stage.sprites.crowd
	var spawn := {6:50,7:100,8:0,9:20,10:20,11:10,13:10}
	var data := {"monsters":{42:spawn},"steering":[]}
	var dash := {"monster":42,"flight":true,"blink":true,"point":Vector2(350,100),"duration":1.0}
	var population := {"units":[[42,10,"Mob",50,100,0,true]]}
	crowd.reset(false,{})
	assert(not scene.actor_request(population))
	crowd.reset(true,{})
	scene.creature_step(data,0)
	var unit:Dictionary = scene.creatures[42]
	scene.display[12] = 0
	scene.display[7] = 0
	for rate in [20,40,41]:
		scene.render_rate = rate
		scene.creature_blink(unit,dash)
		assert((unit.dash.trail!=null)==(rate>40))
	scene.display[12] = 1
	scene.creature_blink(unit,dash)
	assert(not unit.dash.trail)
	scene.display[12] = 0
	scene.creature_blink(unit,dash)
	var first = unit.dash
	var trail = first.trail
	assert(trail and trail.period==0.1 and trail.duration==0.3)
	trail.capture(unit.point,Color.WHITE,[[0,1,[0,0,10,10,0,0]]])
	scene.creature_blink(unit,dash.merged({"point":unit.point},true))
	assert(unit.dash==first and trail.frames.size()==1)
	scene.display[7] = 1
	assert(not scene.actor_request(population))
	crowd.animate(scene.stage.sprites.onscreen,0,scene.display)
	assert(not first.trail and not trail.frames and first.flying)
	scene.creature_step(data,0.25)
	assert(unit.point==Vector2(125,100))
	scene.display[7] = 0
	var request:Dictionary = scene.actor_request({})
	assert(request.motion=="normalrun" and not unit.dash.trail)
	crowd.complete(request,{"image":1,"frames":[[0,0,10,10,0,0]]})
	scene.creature_blink(unit,dash)
	assert(unit.dash.trail and not first.flying)
	data.steering = [{"monster":42,"spell":22,"special":false,"point":unit.point,"direction":3}]
	scene.creature_step(data,0.25)
	assert(unit.dash.flying and not unit.dash.trail and unit.action=="attack1")
	request = scene.actor_request({})
	assert(request.motion=="attack1")
	crowd.complete(request,{"image":2,"frames":[[0,0,10,10,0,0],[0,0,10,10,1,1]]})
	crowd.animate(scene.stage.sprites.onscreen,0.5,scene.display)
	assert(is_equal_approx(crowd.players[[42,10,true]].period,0.35))
	data.steering = []
	scene.creature_step(data,0.8)
	assert(unit.action=="fightstand")
	scene.display[7] = 1
	assert(not scene.actor_request({}))
	crowd.animate(scene.stage.sprites.onscreen,1.3,scene.display)
	scene.display[7] = 0
	request = scene.actor_request({})
	assert(request.motion=="normalstand1" and unit.action=="fightstand")
	crowd.complete(request,{"image":1,"frames":[[0,0,10,10,0,0]]})
	scene.creature_blink(unit,dash.merged({"point":Vector2(80,100)},true))
	var dying = unit.dash
	data.steering = [dash]
	data.monsters[42][9] = 0
	scene.creature_step(data,0)
	assert(not dying.flying and not dying.trail and not scene.creatures.has(42))
	assert(scene.fallen[42].action=="die")
	var dying_request:Dictionary = scene.actor_request({"units":[]})
	assert(dying_request.motion=="die")
	scene.display[7] = 1
	crowd.complete(dying_request,{"image":2,"frames":[[0,0,10,10,0,0]]})
	assert(not scene.actor_request({}) and crowd.clips.is_empty())
	scene.free()
	print("PASS monster trail thresholds, hide/show, duplicate destination, attack interruption and death")
