extends SceneTree

const Track = preload("res://src/game/actors/sprite_transform.gd")

func _initialize():
	verify.call_deferred()

func verify():
	moving_targets()
	local_locks()
	var path := Track.new()
	path.origin = Vector2(1,2)
	path.target = Vector2(4,6)
	path.velocity = 3
	path.acceleration = 4
	path.start(false)
	assert(not path.playing)
	path.play()
	assert(path.value==path.origin and path.duration==1.0)
	path.advance(0.5)
	assert(path.value.is_equal_approx(Vector2(2.2,3.6)))
	path.advance(0.75)
	assert(path.value.x>4 and path.playing)
	path.advance(0.1)
	assert(path.value==path.target and not path.completed)
	path.advance(0.1)
	assert(not path.playing and path.completed)
	path.acceleration = 0
	path.velocity = 5
	path.play()
	path.advance(0.25)
	assert(path.value.is_equal_approx(Vector2(1.75,3)))
	path.stop()
	path.advance(5)
	assert(not path.completed and path.value.is_equal_approx(Vector2(1.75,3)))
	var zoom := Track.new()
	zoom.kind = Track.Kind.ZOOM
	zoom.origin = Vector2.ONE
	zoom.target = Vector2(2,3)
	zoom.duration = 2
	zoom.start(true)
	zoom.advance(1)
	assert(zoom.value==Vector2(1.5,2))
	zoom.advance(2)
	assert(zoom.value==Vector2(2.5,4))
	zoom.advance(0)
	assert(zoom.value==zoom.target)
	var swing := Track.new()
	swing.kind = Track.Kind.SWING
	swing.last = Vector3(0,0,90)
	swing.duration = 2
	swing.start(true)
	swing.advance(1)
	assert((swing.rotation*Vector3.RIGHT).is_equal_approx(Vector3.UP))
	swing.advance(0)
	swing.advance(0)
	assert(not swing.forward)
	swing.advance(0.5)
	assert(swing.rotation.is_equal_approx(Track.angles(Vector3(0,0,45))))
	assert((Track.angles(Vector3(90,90,90))*Vector3.RIGHT).is_equal_approx(Vector3.RIGHT))
	assert(Track.fixed_depth(Vector3(5,6,7),-30)==Vector3(5,6,-30))
	print("PASS sprite transition, zoom, swing, rotation and depth")
	quit()

func moving_targets():
	var node := Node3D.new()
	node.position = Vector3(1,1,100)
	var move := Track.new()
	move.target = Vector2(8,0)
	move.velocity = 4
	move.start(true)
	move.target = Vector2(0,12)
	move.velocity = 2
	move.acceleration = 4
	move.origin = Vector2(1,1)
	move.advance(0.5)
	assert(move.duration==2 and move.value==Vector2(2.5,1))
	move.apply(node)
	assert(node.position==Vector3(2.5,1,0))
	move.advance(1.5)
	assert(move.value==Vector2(13,1))
	move.advance(0)
	assert(move.value==Vector2(0,12) and not move.take_completion())
	move.advance(0)
	assert(move.take_completion() and not move.take_completion())
	move.play()
	move.advance(0.125)
	move.stop()
	move.start(true)
	assert(not move.playing and not move.take_completion())
	move.velocity = 0
	move.acceleration = 0
	move.play()
	move.advance(10)
	assert(move.value==move.origin and move.playing)
	move.target = move.origin
	move.play()
	move.advance(0)
	move.stop()
	move.advance(0.25)
	assert(not move.take_completion())
	move.target = Vector2(10,10)
	move.acceleration = -2
	move.play()
	move.advance(0.1)
	assert(move.value==move.target)
	move.advance(0.1)
	assert(move.take_completion())
	var zoom := Track.new()
	zoom.kind = Track.Kind.ZOOM
	zoom.duration = 2
	zoom.origin = Vector2(2,3)
	zoom.target = Vector2(6,5)
	zoom.play()
	zoom.origin = Vector2(1,1)
	zoom.target = Vector2(7,7)
	zoom.duration = 1
	zoom.advance(0.5)
	assert(zoom.value==Vector2(3,2))
	zoom.apply(node)
	assert(node.scale==Vector3(3,2,0))
	node.scale = Vector3.ONE
	zoom.duration = 0
	zoom.advance(0)
	assert(zoom.value==zoom.target)
	zoom.advance(0)
	assert(not zoom.playing and not zoom.take_completion())
	zoom.play()
	assert(zoom.value==zoom.origin)
	zoom.advance(0)
	assert(zoom.value==zoom.target)
	var sway := Track.new()
	sway.kind = Track.Kind.SWING
	sway.first = Vector3(20,0,45)
	sway.last = Vector3(40,0,95)
	sway.duration = 2
	sway.start(true)
	sway.last = Vector3(0,0,180)
	sway.advance(1.5)
	assert(sway.rotation.is_equal_approx(Track.angles(Vector3(50,0,120))))
	sway.advance(0)
	assert(sway.rotation.is_equal_approx(Track.angles(Vector3(40,0,95))))
	sway.advance(0)
	assert(sway.rotation.is_equal_approx(Track.angles(sway.last)))
	sway.stop()
	sway.play()
	assert(sway.forward and sway.rotation.is_equal_approx(Track.angles(sway.first)))
	sway.apply(node)
	assert(node.quaternion.is_equal_approx(sway.rotation))
	node.free()

func local_locks():
	var carrier := Node3D.new()
	var part := Node3D.new()
	carrier.add_child(part)
	root.add_child(carrier)
	for i in 4:
		carrier.position.z = 20*i
		carrier.rotation.y = i*0.4
		part.position = Vector3(i,i+2,999)
		part.rotation = Vector3.ONE
		part.scale = Vector3(2,3,4)
		Track.lock_depth(part,-10)
		Track.lock_rotation(part,Vector3(90,90,0))
		assert(part.position==Vector3(i,i+2,-10))
		assert(part.scale.is_equal_approx(Vector3(2,3,4)))
		assert((part.quaternion*Vector3.UP).is_equal_approx(Vector3.RIGHT))
		assert(part.global_position.is_equal_approx(carrier.to_global(Vector3(i,i+2,-10))))
	carrier.free()
