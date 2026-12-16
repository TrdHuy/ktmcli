extends "test_actor_turns.gd"

class MotionProbe:
	var stops := 0
	func cancel():
		stops += 1

func check_state_pass():
	super.check_state_pass()
	const Script = preload("res://game/actors/conditions.gd")
	var actual := Field.Conditions.new()
	var expected := Script.new()
	var motion := MotionProbe.new()
	var reference := MotionProbe.new()
	for step in [[4,1,1.0],[5,1,1.25],[4,0,0.0],[21,1,0.2],[6,1,0.4],[9,1,0.2],
		[13,1,0.6],[14,1,0.3],[15,1,0.5],[6,0,0.0],[15,1,0.0],[2,1,0.14]]:
		var row := {2:step[0],3:step[2],4:step[1],5:3,6:4}
		assert(actual.change(row,Vector2.ZERO,motion)==expected.change(row,Vector2.ZERO,reference))
		assert(motion.stops==reference.stops)
		for due in [false,true]:
			actual.refresh(0.03125,due)
			expected.refresh(0.03125,due)
			assert(actual.tint()==expected.tint() and actual.stunned()==expected.stunned())
			assert(actual.active==expected.active and actual.elapsed==expected.elapsed)
			assert(actual.action_allowed()==expected.action_allowed() and actual.move_allowed()==expected.move_allowed())
	for i in 76:
		actual.advance(1.0/60)
		expected.advance(1.0/60)
		assert(actual.active==expected.active and actual.elapsed==expected.elapsed)
	assert(not actual.active)
	var fx = preload("res://game/actors/magic.gd").new()
	fx.aura({1:5,3:9,4:10,5:250,7:1},10,60)
	fx.overlays({},false,0.25,false,{}, {5:Vector2.ZERO},{5:true})
	assert(fx.auras.size()==1)
	fx.overlays({5:Vector2.ZERO},false,0.1,false,{}, {},{})
	assert(fx.auras.size()==1)
	fx.overlays({5:Vector2.ZERO},false,0.1,false,{}, {},{5:true})
	assert(not fx.auras)
	print("PASS status turns ",ProjectSettings.get_setting("ktmcore/actor_turns","script"))
