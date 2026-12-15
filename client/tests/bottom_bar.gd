extends RefCounted

static func run(root,bar):
	root.add_child(bar)
	var view := Vector2(2230,1080)
	bar.layout(view,0.0,0.0)
	assert(bar.showing_skills() and not bar.showing_menu() and bar.skill_shift==Vector2.ZERO)
	assert(bar.nearby.get_center()==Vector2(500,1025))
	assert(bar.toggle.position==Vector2(2106,430) and bar.toggle.size==Vector2(100,100))
	assert(bar.cells.bag.position.y>=view.y)
	bar.toggle.pressed.emit()
	bar.layout(view,0.0,0.1)
	assert(bar.showing_menu() and bar.showing_skills() and bar.skill_shift.y==290)
	bar.layout(view,0.0,0.1)
	assert(bar.showing_menu() and not bar.showing_skills() and bar.skill_shift.y==580)
	assert(bar.cells.bag.get_center().is_equal_approx(Vector2(2037.1922,590.0244)))
	assert(bar.cells.size()==11)
	assert(bar.blocks_attack(view-Vector2(160,147),view,0.0))
	for key in bar.cells:
		assert(Rect2(Vector2.ZERO,view).encloses(bar.cells[key]))
		assert(not bar.toggle.get_rect().intersects(bar.cells[key]))
		for other in bar.cells:
			assert(key==other or not bar.cells[key].intersects(bar.cells[other]))
	bar.switch()
	bar.layout(view,0.0,0.05)
	assert(bar.skill_shift.y==435)
	bar.switch()
	bar.layout(view,0.0,0.0)
	assert(bar.skill_shift==Vector2.ZERO)
	bar.select(true,true)
	bar.layout(view*0.5,20.0,0.0)
	assert(bar.skill_shift.y==290 and bar.nearby.get_center()==Vector2(270,512.5))
	bar.available = false
	assert(not bar.showing_skills() and not bar.showing_menu())
	bar.select(false,true)
	bar.available = true
	bar.layout(view,0.0,0.0)
	assert(bar.showing_skills() and not bar.showing_menu())
	assert(not bar.blocks_attack(view-Vector2(160,147),view,0.0))
	actions(bar)
	bar.free()
	print("PASS bottom bar anchors, switching, interruption, modal visibility and scale")

static func touch(button:Button,index:int,down:bool,cancel:=false,inside:=true):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.canceled = cancel
	event.position = button.size/2 if inside else -Vector2.ONE
	button.gui_input.emit(event)

static func actions(bar):
	assert(bar.jump.get_rect().get_center()==Vector2(1871,677))
	assert(bar.sit.get_rect().get_center()==Vector2(69,1020))
	assert(bar.lock_move.get_rect().get_center()==Vector2(779,870))
	touch(bar.lock_move,1,true)
	touch(bar.lock_move,1,false)
	assert(bar.drain()==[{"op":"lock_move"}])
	assert(bar.set_locked(true)=="Mở chức năng dùng JoyStick chỉ đổi hướng nhân vật.")
	assert(bar.lock_move.tooltip_text=="Mở khóa di chuyển")
	assert(bar.set_locked(false)=="Tắt chức năng dùng JoyStick chỉ đổi hướng nhân vật.")
	assert(bar.lock_move.tooltip_text=="Khóa di chuyển")
	assert(bar.jump.size==Vector2(110,110) and bar.sit.size==Vector2(99,103))
	bar.artwork({})
	assert(bar.sit.text=="Ngồi" and not bar.jump.text.is_empty())
	for view in [Vector2(1280,720),Vector2(1544,720),Vector2(1600,900),Vector2(2230,1080)]:
		for margin in [0.0,40.0]:
			bar.layout(view,margin,0.0)
			var jump:Rect2 = bar.jump.get_rect()
			var sit:Rect2 = bar.sit.get_rect()
			var attack:Vector2 = view-Vector2(160+margin,147)
			assert(jump.get_center().distance_to(attack)>76+jump.size.length()/2)
			for index in 4:
				var center := attack+Vector2.LEFT.rotated(index*0.53)*154
				assert(center.distance_to(center.clamp(jump.position,jump.end))>36)
			var factor := minf(view.x/2230,view.y/1080)
			var stick := Vector2(margin,view.y)+Vector2(300,-300)*factor
			assert(stick.distance_to(stick.clamp(sit.position,sit.end))>175*factor)
			for area in [jump,sit]:
				assert(Rect2(Vector2.ZERO,view).encloses(area))
				assert(not area.intersects(bar.nearby) and not area.intersects(bar.toggle.get_rect()))
				assert(not area.intersects(Rect2(view-Vector2(78,196),Vector2(64,137))))
				assert(not area.intersects(Rect2(view-Vector2(97+margin,291),Vector2(72,72))))
				assert(not area.intersects(Rect2(Vector2(view.x/2-174,view.y-198),Vector2(348,54))))
			bar.select(true,true)
			bar.layout(view,margin,0)
			assert(not bar.jump.visible and bar.sit.visible and not sit.intersects(bar.cells.bag))
			bar.select(false,true)
			bar.layout(view,margin,0)
	touch(bar.jump,2,true)
	touch(bar.jump,1,false)
	assert(bar.drain().is_empty())
	touch(bar.jump,2,false)
	assert(bar.drain()==[{"op":"jump"}] and bar.drain().is_empty())
	touch(bar.sit,1,true)
	touch(bar.sit,1,false,true)
	touch(bar.jump,2,true)
	touch(bar.jump,2,false,false,false)
	assert(bar.drain().is_empty())
	touch(bar.jump,2,true)
	bar.available = false
	bar.layout(Vector2(1280,720),0,0)
	assert(not bar.sit.visible and not bar.jump.visible)
	bar.available = true
	bar.layout(Vector2(1280,720),0,0)
	touch(bar.jump,2,false)
	assert(bar.drain().is_empty())
	touch(bar.sit,1,true)
	touch(bar.sit,1,false)
	assert(bar.drain()==[{"op":"sit"}])
	print("PASS jump and sit anchors, safe areas, hit regions, separate fingers, cancellation and hiding")
