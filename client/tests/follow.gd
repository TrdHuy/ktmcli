extends RefCounted

static func run(camera,selection):
	var origin := Vector2(100,-100)
	var end := Vector2(200,100)
	assert(camera.advance(origin,0.1)==origin)
	assert(camera.advance(end,0.0)==origin)
	var first:Vector2 = camera.advance(end,0.025)
	assert(first.is_equal_approx(origin.lerp(end,1.0-2.0/2.715)))
	for i in 60:
		var next:Vector2 = camera.advance(end,1.0/60)
		assert(next.distance_to(end)<=first.distance_to(end))
		first = next
	assert(first.is_equal_approx(end))
	camera.reset()
	assert(camera.advance(origin,0.016)==origin)
	assert(camera.advance(end,0.016,false)==end)
	var monsters := {42:{"point":end,"prefs":[0,0,0,0,0,0,0,1]}}
	var players := {11:{"point":origin,"lift":100,"prefs":[0,0,0,0,0,0,1,0]}}
	assert(selection.locate(0,origin,players,monsters,{},{})==null)
	assert(selection.locate(11,origin,players,monsters,{},{})==origin+origin*Vector2(1,-1))
	assert(selection.locate(42,origin,players,monsters,{},{})==origin+end*Vector2(1,-1))
	monsters[42].point = Vector2.ZERO
	assert(selection.locate(42,origin,players,monsters,{},{})==origin)
	assert(selection.locate(42,origin,players,{},monsters,{})==origin)
	assert(selection.locate(42,origin,players,{},{},{})==null)
	print("PASS camera damping, target root tracking, hidden models, death and despawn")
