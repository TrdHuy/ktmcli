extends SceneTree

func _initialize():
	call_deferred("run")

func press(x:int,y:int,down:bool):
	var event := InputEventMouseButton.new()
	event.position = Vector2(x,y)/1.5
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)

func tap(x:int,y:int):
	press(x,y,true)
	press(x,y,false)

func run():
	root.size = Vector2i(1280,720)
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	var textures := {}
	if OS.get_cmdline_user_args():
		var image := Image.load_from_file(OS.get_cmdline_user_args()[0])
		textures.bag_window = ImageTexture.create_from_image(image)
	ui.open(textures)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(1280,720))
	var first := {"id":3,"count":5,"name":"One","icon":[],"color":Color.WHITE,"source":{1:2,11:2}}
	var last := {"id":5,"count":1,"name":"Last","icon":[],"color":Color.WHITE,"source":{1:3,11:35}}
	var data := {"capacity":36,"used":2,"slots":{2:first,35:last}}
	var bag = ui.bag
	ui.open_bag(data)
	await process_frame
	await process_frame
	if textures:
		assert(bag.window and bag.window==textures.bag_window)
	assert(bag.scroll.scroll_horizontal==0)
	ui.drain()
	tap(603,554)
	assert(ui.drain().front().row[1]==2)
	tap(648,944)
	assert(ui.drain()==[{"op":"sort_bag"}])
	tap(859,944)
	assert(ui.drain()==[{"op":"stall","action":1}])
	var start := InputEventScreenTouch.new()
	start.position = bag.grid.get_child(2).get_global_rect().get_center()
	start.pressed = true
	Input.parse_input_event(start)
	Input.flush_buffered_events()
	for i in range(1,6):
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(-20,0)
		drag.position = start.position+drag.relative*i
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
	var end := InputEventScreenTouch.new()
	end.pressed = false
	end.position = start.position-Vector2(100,0)
	Input.parse_input_event(end)
	Input.flush_buffered_events()
	await process_frame
	assert(bag.scroll.scroll_horizontal>0 and not ui.drain())
	bag.scroll.scroll_horizontal = 280                      # chín cột ô rộng 1240, khung 960
	await process_frame
	assert(bag.scroll.scroll_horizontal==280)
	var point:Vector2 = bag.grid.get_child(35).get_global_rect().get_center()
	assert(bag.scroll.get_global_rect().has_point(point))
	tap(roundi(point.x*1.5),roundi(point.y*1.5))
	assert(ui.drain().front().row[1]==3)
	data.slots.erase(2)
	ui.open_bag(data)
	await process_frame
	assert(bag.scroll.scroll_horizontal==280)
	press(1373,131,true)
	await create_timer(0.15).timeout
	assert(bag.visible and bag.close.offset_transform_scale.x<1)
	press(1373,131,false)
	assert(not bag.visible)
	ui.open_bag(data)
	await process_frame
	assert(bag.scroll.scroll_horizontal==0)
	tap(603,554)
	assert(not ui.drain())
	ui.free()
	print("PASS bag viewport, Android tap positions, horizontal scroll, close hold, refresh and reopen")
	quit()
