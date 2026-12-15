extends RefCounted

static func check(form):
	var view = form.creation
	var image := Image.create(8,8,false,Image.FORMAT_RGBA8)
	for key in view.SKIN:
		form.skins[key] = ImageTexture.create_from_image(image)
	var clip := {"frames":[[0,0,8,8,-8,-24]],"start":0,"stop":1,"scale":2,"first":4,"repeat":2}
	form.picker.intros = [clip,clip]
	form.picker.sheets = [form.skins.male,form.skins.female]
	form.display("creation",[],[{"id":6,"label":"A"},{"id":7,"label":"B"}])
	assert(view.visible and not form.picker.visible and not form.button.visible)
	assert(not form.village.visible and not form.sex.visible and not form.plain_name.visible)
	assert(form.nickname==view.field and form.nickname.visible)
	assert(view.tabs[0].button_pressed and view.model.texture==form.skins.male)
	assert(view.name_plate.texture==form.skins.name and view.create.texture_normal==form.skins.create)
	form.nickname.text = "ĐườngMôn"
	view.tabs[1].pressed.emit()
	assert(not view.tabs[0].button_pressed and view.tabs[1].button_pressed)
	assert(view.model.texture==form.skins.female and form.drain().is_empty())
	view.create.pressed.emit()
	assert(form.drain()==[{"op":"create","nickname":"ĐườngMôn","sex":1,"village":6}])
	form.display("creation",[],[])
	view.create.pressed.emit()
	assert(form.drain()[0].village==-1)
	form.display("playing",[])
	assert(not view.visible and view.model.texture==null and not view.model.is_processing())
	assert(view.name_plate.texture==null and view.sheets.is_empty() and form.sex.selected==0)
	assert(view.field.text.is_empty() and form.skins.is_empty())
