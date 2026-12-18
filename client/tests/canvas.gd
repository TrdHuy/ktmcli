extends RefCounted

static func check_input(canvas):
	var buttons := []
	for i in 5:
		var button := Button.new()
		button.toggle_mode = true
		button.size = Vector2(100,75)
		buttons.append(button)
	# Deliberately mount the topmost control first.
	canvas.add_static(buttons[4])
	canvas.add_ui(buttons[3],true)
	canvas.add_ui(buttons[2])
	canvas.add_main(buttons[1])
	canvas.add_underlay(buttons[0])
	for index in range(4,-1,-1):
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = Vector2(25,25)
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			canvas.get_viewport().push_input(event,true)
		for i in index:
			assert(not buttons[i].button_pressed)
		assert(buttons[index].button_pressed)
		buttons[index].hide()
	for button in buttons:
		button.free()

static func check(canvas):
	assert(canvas.size==canvas.get_viewport_rect().size)
	assert(canvas.get_children()==[canvas.underlay,canvas.dynamic,canvas.on_top,canvas.persistent])
	assert(canvas.dynamic.get_children()==[canvas.main])
	for layer in [canvas,canvas.underlay,canvas.main,canvas.dynamic,canvas.on_top,canvas.persistent]:
		assert(layer.mouse_filter==Control.MOUSE_FILTER_IGNORE and layer.size==canvas.size)
	check_input(canvas)
	var scene := PackedScene.new()
	var template := Control.new()
	template.position = Vector2(18,22)
	assert(scene.pack(template)==OK)
	template.free()
	# Prefab components may already have a parent outside the scene tree.
	var detached := Control.new()
	var child = canvas.create_ui(scene)
	detached.add_child(child)
	canvas.add_underlay(child)
	assert(child in canvas.underlay.get_children() and child.position==Vector2(18,22))
	canvas.add_ui(child,true)
	assert(child in canvas.on_top.get_children() and child.position==Vector2(18,22))
	detached.free()
	child.free()
	var caption = canvas.create_ui(scene)
	var hud = canvas.create_ui(scene)
	var dialog = canvas.create_ui(scene)
	var form = canvas.create_ui(scene)
	var notice = canvas.create_ui(scene)
	assert(hud!=dialog and not hud.is_inside_tree())
	canvas.add_ui(dialog)
	canvas.add_main(hud)
	canvas.add_underlay(caption)
	canvas.add_static(notice)
	canvas.add_ui(form,true)
	assert(canvas.dynamic.get_children()==[canvas.main,dialog])
	for node in [caption,hud,dialog,form,notice]:
		assert(node.is_inside_tree() and node.position==Vector2(18,22))
	assert(canvas.underlay.is_ancestor_of(caption) and canvas.main.is_ancestor_of(hud))
	assert(canvas.on_top.is_ancestor_of(form) and canvas.persistent.is_ancestor_of(notice))
	canvas.add_ui(hud,true)
	assert(canvas.on_top.is_ancestor_of(hud) and hud.position==Vector2(18,22))
	canvas.add_main(hud)
	canvas.destroy_main()
	assert(hud.is_queued_for_deletion() and not dialog.is_queued_for_deletion())
	var another = canvas.create_ui(scene)
	canvas.add_main(another)
	canvas.destroy_dynamic()
	assert(another.is_queued_for_deletion() and dialog.is_queued_for_deletion())
	assert(not canvas.main.is_queued_for_deletion() and not canvas.dynamic.is_queued_for_deletion())
	assert(not caption.is_queued_for_deletion() and not form.is_queued_for_deletion())
	canvas.destroy_top()
	assert(form.is_queued_for_deletion() and not caption.is_queued_for_deletion())
	canvas.destroy_underlay()
	assert(caption.is_queued_for_deletion() and not notice.is_queued_for_deletion())
	var removed = canvas.create_ui(scene)
	canvas.add_ui(removed)
	canvas.remove_ui(removed)
	canvas.remove_ui(canvas.main)
	assert(removed.is_queued_for_deletion() and not canvas.main.is_queued_for_deletion())
	assert(not notice.is_queued_for_deletion())
