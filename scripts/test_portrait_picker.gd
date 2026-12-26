extends SceneTree

const Profile = preload("res://src/ui/profile.gd")

func _initialize():
	verify.call_deferred()

func tap(point:Vector2):
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse,true)

func swipe(point:Vector2):
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	for i in 7:
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(0,-18)
		point += motion.relative
		motion.position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
	mouse = InputEventMouseButton.new()
	mouse.position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = false
	root.push_input(mouse,true)

func verify():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		root.size = Vector2i(1280,720)
		await process_frame
	var portraits := {}
	var images := {}
	if args.size()==2:
		var reader := ZIPReader.new()
		assert(reader.open(args[0])==OK)
		portraits = JSON.parse_string(reader.read_file("visuals.json").get_string_from_utf8()).portraits
		for row in portraits.values():
			var image := Image.new()
			assert(image.load_png_from_buffer(reader.read_file(row.SpriteName+".png"))==OK)
			images[row.SpriteName] = ImageTexture.create_from_image(image)
		reader.close()
	else:
		for i in 6:
			portraits[str(i)] = {"ID":i,"Sex":0,"SpriteName":str(i)}
		portraits["1000"] = {"ID":1000,"Sex":1,"SpriteName":"F"}
	var ui = Profile.new()
	root.add_child(ui)
	ui.size = root.get_visible_rect().size
	ui.show()
	ui.panel.position = (ui.size-ui.panel.size)/2
	ui.panel.show()
	ui.launch.hide()
	ui.mode.hide()
	ui.portrait_hit.hide()
	ui.populate(portraits,images,0)
	ui.update_face(9,0,portraits,images)
	ui.face.pressed.emit()
	await process_frame
	await process_frame
	assert(ui.picker.visible and ui.list.get_child_count()==6)
	var surface:StyleBox = ui.picker.frame.get_theme_stylebox("panel")
	assert(surface is StyleBoxFlat and surface.bg_color.a==1.0)
	var point:Vector2 = ui.list.get_child(1).get_global_rect().get_center()
	if args.size()==2:
		await RenderingServer.frame_post_draw
		var output := root.get_texture().get_image()
		assert(output.save_png(args[1])==OK)
		print("CAPTURE ",output.get_size()," center ",point*Vector2(output.get_size())/ui.size)
		quit()
		return
	assert(ui.list.columns==3 and (point*Vector2(1920,1080)/ui.size).distance_to(Vector2(960,559))<3)
	tap(point)
	assert(not ui.picker.visible and ui.events.pop_front()=={"op":"portrait","id":1})
	ui.face.pressed.emit()
	swipe(point)
	await process_frame
	assert(ui.picker.scroll.scroll_vertical>0 and not ui.events and ui.picker.visible)
	var last:Vector2 = ui.list.get_child(5).get_global_rect().get_center()
	tap(last)
	assert(ui.events.pop_front()=={"op":"portrait","id":5})
	ui.face.pressed.emit()
	assert(ui.picker.scroll.scroll_vertical==0)
	tap(ui.picker.close.get_global_rect().get_center())
	assert(not ui.picker.visible and not ui.events)
	ui.face.pressed.emit()
	ui.panel.hide()
	assert(not ui.picker.visible)
	ui.free()
	print("PASS portrait picker grid, scroll, reopen, selection and dismissal")
	quit()
