extends RefCounted

static func run(magic):
	# The interval between the two original direction ranges falls back to right.
	for pair in [[123.71,7],[123.73,12],[123.76,6]]:
		assert(magic.direction(Vector2.RIGHT.rotated(deg_to_rad(pair[0])))==pair[1])
	var row := {1:8,2:100,3:0,4:0,5:200,6:0,7:-1,8:100,9:2.0,10:false,11:0.0}
	var fly := {"frames":[1,2],"image":null,"name":"air","sound":1}
	magic.spawn(row,{},60,false)
	var pending:Dictionary = magic.take()
	assert(not magic.advance(0.25,{}))
	magic.complete(pending,fly)
	var first:Dictionary = magic.advance(0.6,{})[0]
	assert(first.point==Vector2(25,0) and first.rect==1 and magic.sounds.has("air"))
	assert(magic.advance(0.25,{})[0].rect==2 and not magic.sounds)
	assert(magic.advance(0.25,{})[0].rect==2 and not magic.sounds)
	magic.spawn(row,{},60,true)
	assert(not magic.motion)
	magic.clear()
	# A target can change bearing or disappear even while a sprite sheet is loading.
	row[7] = 9
	var points := {9:Vector2(200,0)}
	magic.spawn(row,points,60,false)
	magic.complete(magic.take(),fly)
	assert(magic.advance(0.1,points)[0].point==Vector2(10,0))
	points[9] = Vector2(0,200)
	var turn:Dictionary = magic.advance(0.1,points)[0]
	assert(turn.point.is_equal_approx(Vector2(10,0).move_toward(points[9],10)) and turn.rect==1)
	pending = magic.take()
	assert(pending.direction==8 and not magic.sounds)
	magic.complete(pending,{"frames":[3,4],"image":null,"name":"turn","sound":2})
	assert(magic.advance(0.1,points)[0].rect==3 and magic.sounds.has("turn"))
	points[9] = Vector2(-200,0)
	magic.advance(0.1,points)
	pending = magic.take()
	assert(not magic.advance(0.1,{}) and not magic.motion)
	magic.complete(pending,fly)
	assert(not magic.advance(0.1,points) and not magic.sounds)
	row[8] = 10
	magic.spawn(row,points,60,false)
	assert(not magic.motion)
	row[8] = 100
	points[9] = Vector2(20,0)
	magic.spawn(row,points,60,false)
	assert(not magic.advance(0.1,points) and not magic.motion)
	magic.clear()

	# Zero speed takes the stationary branch at the origin even with a different end.
	row[7] = -1
	row[8] = 0
	magic.spawn(row,{},60,false)
	pending = magic.take()
	assert(pending.direction==0)
	var fade := {"image":null,"frames":[4,5,6],"name":"exit","sound":3}
	var both := fly.duplicate()
	both.companion = {"phase":"FadeOut","clip":fade}
	magic.complete(pending,both)
	assert(magic.advance(0.25,{})[0].point==Vector2.ZERO)
	assert(magic.advance(0.25,{})[0].rect==2)
	assert(magic.advance(0.4,{})[0].rect==4 and magic.sounds.has("exit"))
	assert(magic.advance(0.25,{})[0].rect==5 and not magic.sounds)
	assert(magic.advance(0.25,{})[0].rect==6)
	assert(not magic.advance(0.1,{}) and not magic.motion)
	magic.clear()

	# A one-sprite loop still triggers a sound once per cycle, including the
	# extra update between the end of the old cycle and frame zero of the next.
	row[5] = 0
	row[10] = true
	magic.spawn(row,{},60,false)
	magic.complete(magic.take(),{"frames":[1],"image":null,"sound":1,"name":"air"})
	assert(magic.advance(0.5,{})[0].rect==1 and magic.sounds.has("air"))
	assert(magic.advance(0.1,{})[0].rect==1 and not magic.sounds)
	assert(magic.advance(0.1,{})[0].rect==1 and magic.sounds.has("air"))
	magic.clear()
	print("PASS independent flight movement, target turn, pending despawn, stationary fallback, loop and fade")
