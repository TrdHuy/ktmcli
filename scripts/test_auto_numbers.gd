extends SceneTree

func _initialize():
	verify.call_deferred()

func tap(control:Control):
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		mouse.position = control.get_global_rect().get_center()
		root.push_input(mouse,true)

func verify():
	var ui := preload("res://src/ui/auto_panel.gd").new()
	root.add_child(ui)
	ui.show()
	ui.layout(root.get_visible_rect().size)
	var source := preload("res://src/infra/network/driver/preferences.gd").defaults()
	var original := source.duplicate(true)
	ui.open(source)
	var visited := []
	for slot in ui.fields:
		if slot[2] is CheckButton:
			continue
		ui.select(slot[0]-1)
		await process_frame
		var previous = slot[2].value
		tap(slot[2])
		assert("numbers" in ui)
		var dialog = ui.numbers.dialog
		assert(dialog.visible and dialog.edit.text==str(slot[2].min_value))
		assert(dialog.content.text==ui.INPUT_HINTS[Vector2i(slot[0],slot[1])])
		tap(dialog.cancel)
		assert(not dialog.visible and slot[2].value==previous)
		tap(slot[2])
		dialog.edit.text = "1001"
		dialog.edit.text_changed.emit(dialog.edit.text)
		tap(dialog.accept)
		assert(slot[2].value==slot[2].max_value and ui.events.is_empty())
		visited.append(slot)
	assert(visited.size()==8 and source==original)
	ui.finish(false)
	assert(ui.events.is_empty() and source==original)
	ui.open(source)
	ui.select(2)
	var field = visited.back()[2]
	assert(field.value==original[3][2])
	tap(field)
	tap(ui.numbers.dialog.more)
	tap(ui.numbers.dialog.accept)
	ui.finish(true)
	var saved = ui.events.pop_front()
	assert(saved.op=="save_auto" and saved.values[3][2]==1 and source==original)
	ui.free()
	print("PASS eight numeric settings, modal defaults, range validation, cancel and save")
	quit()
