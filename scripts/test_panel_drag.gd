extends SceneTree

func _initialize():
	verify.call_deferred()

func mouse(point:Vector2,down:bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	root.push_input(event,true)

func tap(button:Button):
	var point := button.get_global_rect().get_center()
	mouse(point,true)
	mouse(point,false)

func verify():
	var drag := preload("res://src/ui/panel_drag.gd").new()
	var screen := Vector2(400,300)
	var box := Rect2(50,50,200,100)
	drag.begin(1,Vector2(50,50))
	assert(drag.move(2,Vector2(90,90),box,screen)==box.position)
	assert(drag.move(1,Vector2(200,50),box,screen)==box.position)
	assert(drag.move(1,Vector2(199,50),box,screen)==Vector2(49,50))
	assert(drag.move(1,Vector2(199,0),box,screen)==box.position)
	assert(drag.move(1,Vector2(149,150),box,screen)==Vector2(0,200))
	drag.finish(1)
	assert(drag.move(1,Vector2(120,100),box,screen)==box.position)
	const Console = preload("res://src/ui/diagnostic_panel.gd")
	Console.write_debug(Console.Severity.LOG,"No console")
	var panel := Console.new()
	root.add_child(panel)
	var view := root.get_visible_rect().size
	var home := panel.position
	assert(panel.scale.is_equal_approx(Vector2.ONE*minf(view.x/2230,view.y/1080)))
	assert(not panel.visible and panel.size.is_equal_approx(Vector2(600,300)))
	Console.write_debug(Console.Severity.LOG,"Hidden")
	panel.show()
	assert(not panel.lines.get_child_count())
	for i in 50:
		panel.write("log",str(i))
	for kind in ["warning","error","info","success","exception"]:
		panel.write(kind,"[b]text")
	await process_frame
	assert(panel.lines.get_child_count()==50 and panel.lines.get_child(0).get_parsed_text()=="[LOG] 5")
	for i in 5:
		var prefix:String = ["ERROR","ERROR","INFO","SUCCESS","EXCEPTION"][i]
		assert(panel.lines.get_child(45+i).get_parsed_text()=="[%s] [b]text"%prefix)
	assert(panel.lines.get_child(0).size.x>0)
	var center := panel.title.get_global_rect().get_center()
	mouse(center,true)
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = center+Vector2(-30,20)
	root.push_input(move,true)
	mouse(move.position,false)
	assert(panel.position.is_equal_approx(home+Vector2(-30,20)))
	tap(panel.zoom)
	assert(panel.maximized and panel.size.is_equal_approx(Vector2(1200,800)) and panel.zoom.text=="Thu nhỏ")
	assert(panel.position.is_equal_approx(home-Vector2(600,0)*panel.scale))
	await process_frame
	tap(panel.zoom)
	assert(not panel.maximized and panel.position.is_equal_approx(home))
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.index = 2
	touch.position = center
	root.push_input(touch,true)
	var slide := InputEventScreenDrag.new()
	slide.index = 2
	slide.position = center+Vector2(-30,15)
	root.push_input(slide,true)
	touch.pressed = false
	touch.position = slide.position
	root.push_input(touch,true)
	assert(panel.position.is_equal_approx(home+Vector2(-30,15)))
	tap(panel.clear)
	assert(not panel.lines.get_child_count())
	Console.write_debug(-1,"Invalid")
	Console.write_debug(6,"Invalid")
	assert(not panel.lines.get_child_count())
	for level in 6:
		Console.write_debug(level,str(level))
	assert(panel.lines.get_child_count()==6)
	for i in 6:
		var tag:String = ["LOG","SUCCESS","INFO","ERROR","ERROR","EXCEPTION"][i]
		assert(panel.lines.get_child(i).get_parsed_text()=="[%s] %d"%[tag,i])
	tap(panel.close)
	Console.write_debug(Console.Severity.ERROR,"Closed")
	assert(not Console.current)
	await process_frame
	assert(not is_instance_valid(panel))
	Console.write_debug(Console.Severity.EXCEPTION,"Disposed")
	print("PASS dormant console drag, boundaries, labels, capacity and controls")
	quit()
