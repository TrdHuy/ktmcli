extends SceneTree

const Track = preload("res://game/actors/sprite_transform.gd")

func _initialize():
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
