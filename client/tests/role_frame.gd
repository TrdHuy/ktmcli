extends RefCounted

static func check(form):
	var image := Image.create(8,8,false,Image.FORMAT_RGBA8)
	for key in ["scene","logo","back","slot","picked","exit","enter"]:
		form.skins[key] = ImageTexture.create_from_image(image)
	form.display("roster",[{"name":"An","level":11}])
	var frame = form.frame
	assert(frame.visible and frame.back.visible and frame.exit_game.visible and frame.enter.visible)
	assert(not form.button.visible and frame.scene.texture==form.skins.scene)
	assert(frame.scene.get_global_rect()==form.get_viewport_rect())
	assert(frame.logo.texture==form.skins.logo)
	var slots:Array = form.picker.slots
	assert(slots[0].fields[0].visible and not slots[1].fields[0].visible)
	# Khung đang chọn giữ tấm nền, viền vàng `picked` vẽ đè lên (KiemTheMobile#299).
	assert(slots[0].button.button_pressed and slots[0].button.get_theme_stylebox("pressed").texture==form.skins.slot)
	assert(form.picker.picked==form.skins.picked)
	assert(slots[1].button.get_theme_stylebox("normal").texture==form.skins.slot)
	frame.enter.pressed.emit()
	frame.back.pressed.emit()
	frame.exit_game.pressed.emit()
	assert(form.drain()==[{"op":"select","index":0},{"op":"role_back"},{"op":"role_exit"}])
	form.display("loading_villages",[])
	assert(frame.visible and not frame.back.visible)
	form.display("creation",[])
	assert(frame.visible and frame.back.visible and not frame.enter.visible and not frame.exit_game.visible)
	assert(form.button.visible and form.button.text=="Tạo")
	form.display("playing",[])
	assert(not frame.visible and frame.scene.texture==null and frame.back.texture_normal==null)
	assert(form.picker.picked==null)
	assert(form.skins.is_empty() and not slots[0].button.has_theme_stylebox_override("pressed"))
