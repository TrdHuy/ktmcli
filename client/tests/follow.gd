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
	var actors := [{"actor":[1],"portal":true,"pos":origin},{"actor":[42],"portal":false,"pos":end}]
	var players := [{"id":11,"pos":origin}]
	assert(selection.locate(1,actors,players,[])==null)
	assert(selection.locate(11,actors,players,[])==origin)
	assert(selection.locate(42,actors,players,[])==end)
	actors[1].pos = Vector2.ZERO
	assert(selection.locate(42,actors,players,[])==Vector2.ZERO)
	assert(selection.locate(42,actors,players,[0,0,0,0,0,0,0,1])==null)
	assert(selection.locate(42,[],players,[])==null)
	print("PASS camera damping, reset, target tracking, hidden units and despawn")
