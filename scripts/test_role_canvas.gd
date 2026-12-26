extends SceneTree

func _initialize():
	verify.call_deferred()

func tap(point:Vector2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.startup.hide()
	var form = ui.form.form
	var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	var clip := {"frames":[[0,0,8,8,-8,-24]],"start":0,"stop":1,"scale":1,"first":4.0,"repeat":2.0}
	for extent in [Vector2i(1920,1080),Vector2i(1920,1200),Vector2i(2400,1080)]:
		root.size = extent
		var view := root.get_visible_rect().size
		var factor := minf(view.x/2230,view.y/1080)
		for key in ["scene","logo","back","slot","picked","exit","enter","male","male_on","female","female_on","name","create"]:
			form.skins[key] = sheet
		form.picker.sheets = [sheet,sheet]
		form.picker.intros = [clip,clip]
		ui.show_session({"phase":"roster","role":0,"enabled":true,"choices":[{"name":"An","level":1,"sex":0}]})
		ui.layout(view)
		await process_frame
		var enter := view-Vector2(130,52)*factor
		assert(form.frame.enter.get_global_rect().get_center().distance_to(enter)<1)
		assert(form.frame.back.size.distance_to(Vector2(168,168)*factor)<1)
		assert(form.frame.scene.get_global_rect().size==view)
		assert(is_equal_approx(form.picker.model.scale.x,factor))
		assert(is_equal_approx(form.picker.slots[0].button.scale.x,factor))
		tap(enter.round())
		assert(form.events.pop_front()=={"op":"select","index":0})
		tap(Vector2(182*factor,view.y/2-53.75*factor).round())
		assert(form.events.pop_front()=={"op":"new_role"})
		ui.show_session({"phase":"creation","role":0,"enabled":true,"options":[{"id":7,"label":"A"}]})
		ui.layout(view)
		await process_frame
		tap(Vector2(135*factor,view.y-117*factor).round())
		assert(not form.creation.male_on)
		tap(Vector2(view.x/2,view.y-63.5*factor).round())
		assert(form.nickname.has_focus())
		form.nickname.text = "Lan"
		tap((view-Vector2(251,85)*factor).round())
		assert(form.events.pop_front()=={"op":"create","nickname":"Lan","sex":1,"village":7})
	ui.show_session({"phase":"roster","role":0,"enabled":true,"choices":[]})
	form.submit()
	ui.drain()
	var prompt = ui.client_dialog
	assert(prompt.visible and prompt.accept.visible and not prompt.cancel.visible)
	assert(prompt.current.content=="Xin hãy chọn một nhân vật." and not form.selection_error)
	prompt.accept.pressed.emit()
	assert(not prompt.visible and form.events.is_empty())
	form.choose_slot(-1)
	ui.drain()
	assert(prompt.visible and not prompt.accept.visible and not prompt.cancel.visible)
	ui.show_session({"phase":"creation","role":0,"enabled":true,"options":[]})
	assert(not prompt.visible and not prompt.current)
	ui.free()
	print("PASS role canvas selection, empty slot, name, female and create across three aspect ratios")
	quit()
