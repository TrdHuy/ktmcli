extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var pivot := Node3D.new()
	root.add_child(pivot)
	pivot.rotate_y(PI/2)
	pivot.scale = Vector3(2,1,3)
	var mover := preload("example_movement.gd").new()
	pivot.add_child(mover)
	mover.set_process(false)
	mover.global_position = Vector3(7,2,-1)
	# Example.unity has a world-space velocity of (3, 0, 0).
	mover.velocity = Vector3(3,0,0)
	for delta in [0.0,0.125,0.375,0.5]:
		mover._process(delta)
	assert(mover.global_position.is_equal_approx(Vector3(10,2,-1)))
	mover.velocity = Vector3(-2,4,1)
	mover._process(0.25)
	assert(mover.global_position.is_equal_approx(Vector3(9.5,3,-0.75)))
	pivot.free()
	print("PASS world-space example movement")
	quit()
