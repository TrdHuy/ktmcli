extends SceneTree

func _initialize():
	call_deferred("exercise")

func tap(slot:int, where:Vector2, down:bool):
	var finger := InputEventScreenTouch.new()
	finger.index = slot
	finger.position = where
	finger.pressed = down
	root.push_input(finger,true)

func exercise():
	var world = load("res://field.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var view := root.get_visible_rect().size
	var hub := Vector2(164,view.y-147)
	var strike := view-Vector2(160,147)
	var equip := Vector2(view.x-118,75)
	for gear in 2:
		tap(0,hub,true)
		for d in 8:
			var move := InputEventScreenDrag.new()
			move.index = 0
			move.position = hub+Vector2.DOWN.rotated(d*PI/4)*79
			root.push_input(move,true)
			await process_frame
			await process_frame
			assert(world.pad.octant==d and world.action.ends_with("Run"))
			tap(1,strike,true)
			tap(1,strike,false)
			await process_frame
			assert(world.striking and world.pad.owner_finger==0)
			assert(world.action==("MeleeWCut" if gear==0 else "FreeAttack"))
			world.age = 2000
			await process_frame
		tap(0,hub,false)
		await process_frame
		assert(world.pad.intent==Vector2.ZERO and world.action.ends_with("Stand"))
		tap(1,equip,true)
		tap(1,equip,false)
		await process_frame
		assert(world.armed==(gear==1))
	assert(not world.walkable(Vector2(-10,100)))
	assert(not world.walkable(Vector2(30000,100)))
	for clip in world.clips.values():
		assert(clip.poses.size()==8*clip.count)
		for pose in clip.poses:
			assert(not pose.is_empty())
	print("PASS eight headings, simultaneous touch, two sets, map limits")
	quit()
