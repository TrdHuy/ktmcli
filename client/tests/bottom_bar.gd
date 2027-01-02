extends RefCounted

static func run(root,bar):
	root.add_child(bar)
	var view := Vector2(2230,1080)
	bar.layout(view,0.0,0.0)
	assert(bar.showing_skills() and not bar.showing_menu() and bar.skill_shift==Vector2.ZERO)
	assert(bar.nearby.get_center()==Vector2(510,1012))
	assert(bar.toggle.position==Vector2(2106,430) and bar.toggle.size==Vector2(100,100))
	assert(bar.cells.bag.position.y>=view.y)
	bar.toggle.pressed.emit()
	bar.layout(view,0.0,0.1)
	assert(bar.showing_menu() and bar.showing_skills() and bar.skill_shift.y==290)
	bar.layout(view,0.0,0.1)
	assert(bar.showing_menu() and not bar.showing_skills() and bar.skill_shift.y==580)
	assert(bar.cells.bag.get_center().is_equal_approx(Vector2(2037.1922,590.0244)))
	assert(bar.cells.size()==11)
	assert(bar.blocks_attack(bar.SkillBar.hub(view,0),view,0.0))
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
	assert(bar.skill_shift.y==290 and bar.nearby.get_center()==Vector2(275,506))
	bar.available = false
	assert(not bar.showing_skills() and not bar.showing_menu())
	bar.select(false,true)
	bar.available = true
	bar.layout(view,0.0,0.0)
	assert(bar.showing_skills() and not bar.showing_menu())
	assert(not bar.blocks_attack(bar.SkillBar.hub(view,0),view,0.0))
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
	assert(bar.sit.get_rect().get_center()==Vector2(90,1012))
	assert(bar.lock_move.get_rect().get_center()==Vector2(690,868))
	touch(bar.lock_move,1,true)
	touch(bar.lock_move,1,false)
	assert(bar.drain()==[{"op":"lock_move"}])
	assert(bar.set_locked(true)=="Mở chức năng dùng JoyStick chỉ đổi hướng nhân vật.")
	assert(bar.lock_move.tooltip_text=="Mở khóa di chuyển")
	assert(bar.set_locked(false)=="Tắt chức năng dùng JoyStick chỉ đổi hướng nhân vật.")
	assert(bar.lock_move.tooltip_text=="Khóa di chuyển")
	assert(bar.jump.size==Vector2(140,140) and bar.sit.size==Vector2(112,112))
	assert(bar.jump.get_rect().get_center().is_equal_approx(bar.SkillBar.hub(Vector2(2230,1080),0)+bar.SkillBar.inner(4)))
	assert(bar.setup.get_global_rect().get_center().is_equal_approx(Vector2(1952,1022)))
	bar.artwork({})
	assert(bar.sit.text=="Ngồi" and not bar.jump.text.is_empty())
	for view in [Vector2(1280,720),Vector2(1544,720),Vector2(1600,900),Vector2(2230,1080),Vector2(1920,1200),Vector2(2340,1080),Vector2(2176,1812)]:
		for margin in [0.0,40.0]:
			bar.layout(view,margin,0.0)
			var jump:Rect2 = bar.jump.get_rect()
			var sit:Rect2 = bar.sit.get_rect()
			var factor := minf(view.x/2230,view.y/1080)
			var skills = bar.SkillBar.new()
			skills.refresh({"bar":[{"id":1,"timer":{"duration":0.0,"left":0.0}},{},{},{},{}],"margin":margin,"aura":{"id":4}},{},view,0)
			var stick := Vector2(margin,view.y)+Vector2(300,-300)*factor
			var quick := Rect2(view-Vector2(margin,0)-Vector2(608,126)*factor,Vector2(197,93)*factor)
			var pieces := [bar.mount_area,bar.config_area,bar.setup.get_global_rect(),sit,bar.quick.friends.get_rect(),bar.quick.guild.get_rect(),bar.nearby,
				bar.lock_move.get_rect(),bar.toggle.get_rect(),quick]
			for i in pieces.size():
				var piece:Rect2 = pieces[i]
				assert(Rect2(Vector2.ZERO,view).encloses(piece),"%d ra ngoài %s"%[i,view])
				assert(stick.distance_to(stick.clamp(piece.position,piece.end))>175*factor,"%d đè cần điều khiển"%i)
				for other in pieces.slice(i+1):
					assert(not piece.grow(-0.5).intersects(other),"%d %s %s"%[i,piece,other])
				for cell in skills.cells:
					if cell.size()>2:
						assert(not piece.intersects(cell[2]),"%d đè cột nút"%i)
					elif i>1:
						assert(cell[0].distance_to(cell[0].clamp(piece.position,piece.end))>cell[1],"%d đè nút kỹ năng"%i)
					else:                                    # hai nút thoi: chỉ góc trống của vùng chạm được sát nút tròn
						assert(cell[0].distance_to(piece.get_center())>cell[1]+piece.size.x*0.42,"%d đè nút kỹ năng"%i)
				assert(jump.get_center().distance_to(jump.get_center().clamp(piece.position,piece.end))>jump.size.x/2,"%d đè khinh công"%i)
			skills.cells.push_front([jump.get_center(),jump.size.x/2])   # nút tròn như các ô kỹ năng
			assert(Rect2(Vector2.ZERO,view).encloses(jump))
			for i in skills.cells.size():
				for other in skills.cells.slice(i+1):
					var one:Array = skills.cells[i]
					if other.size()>2:
						assert(one.size()>2 and not one[2].grow(-0.5).intersects(other[2]) or one.size()==2 and one[0].distance_to(one[0].clamp(other[2].position,other[2].end))>=one[1])
					else:
						assert(one[0].distance_to(other[0])>=one[1]+other[1])
			skills.free()
			bar.select(true,true)
			bar.layout(view,margin,0)
			assert(not bar.jump.visible and not bar.setup.visible and bar.sit.visible and not sit.intersects(bar.cells.bag))
			bar.select(false,true)
			bar.layout(view,margin,0)
	touch(bar.setup,4,true)
	touch(bar.setup,4,false)
	assert(bar.drain()==[{"op":"tree","action":"keys"}])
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
