extends SceneTree

const Art = preload("res://infra/content/first_screen.gd")
const Model = preload("res://app/client_dialog.gd")
const Prompt = preload("res://ui/client_dialog.gd")

func _initialize():
	call_deferred("verify")

func fixture(path:String) -> Dictionary:
	var archive := ZIPPacker.new()
	assert(archive.open(path)==OK)
	for key in [Art.BACK,Art.LOGO,Art.DIALOG]:
		var image := Image.create(700,457,false,Image.FORMAT_RGBA8)
		image.fill(Color.GOLD)
		assert(archive.start_file(key)==OK)
		assert(archive.write_file(image.save_png_to_buffer())==OK)
		assert(archive.close_file()==OK)
	assert(archive.close()==OK)
	return {"size":FileAccess.open(path,FileAccess.READ).get_length(),"sha256":FileAccess.get_sha256(path)}

func tap(point:Vector2):
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)

func verify():
	root.size = Vector2i(1280,720)
	var path := "user://dialog-%d.zip"%Time.get_ticks_usec()
	var item := fixture(path)
	var images := Art.read_pack(path,item)
	var controls := Art.read_pack(path,item,true)
	assert(controls.has_all([Art.DIALOG,Art.LOGO]) and not controls.has(Art.BACK))
	assert(Art.read_pack(path,{"size":item.size,"sha256":"0".repeat(64)},true).is_empty())
	assert(DirAccess.remove_absolute(path)==OK)
	var prompt := Prompt.new()
	root.add_child(prompt)
	var frame = prompt.frame
	prompt.layout(Vector2(1280,720))
	var update := Model.update_resources()
	var point := Vector2(790,665)/1.5
	prompt.present(update)
	assert(prompt.accept.get_global_rect().has_point(point))
	tap(point)
	assert(prompt.events.pop_front()==update.ok and not prompt.visible)
	frame.decorate(images[Art.DIALOG])
	prompt.present(update)
	assert(frame.is_visible_in_tree() and not prompt.panel.visible)
	assert(frame.accept.get_global_rect().has_point(point))
	assert(not frame.cancel.get_global_rect().has_point(point))
	tap(point)
	assert(prompt.events.pop_front()==update.ok and not prompt.visible)
	prompt.present(update)
	tap(frame.cancel.get_global_rect().get_center())
	assert(prompt.events.pop_front()==update.cancel and not prompt.visible)
	prompt.present(Model.waiting("login"))
	assert(not frame.accept.visible and not frame.cancel.visible)
	tap(point)
	assert(prompt.visible and not prompt.events)
	prompt.layout(Vector2(2400,1080))
	prompt.present(Model.message("Test","Title",{}))
	assert(frame.title.text=="Title" and frame.body.text=="Test")
	assert(frame.accept.visible and not frame.cancel.visible)
	assert(frame.accept.get_global_rect().get_center().is_equal_approx(Vector2(1205.5831,675)))
	frame.accept.pressed.emit()
	assert(not prompt.visible and not prompt.events)
	prompt.present(Model.message("Cancel","Title",null,{}))
	assert(not frame.accept.visible and frame.cancel.visible)
	prompt.dismiss()
	assert(not frame.visible and frame.body.text.is_empty())
	prompt.free()
	print("PASS dialog frame from verified intro, cold and warm taps, waiting and one-button states")
	quit()
