extends RefCounted

static func check(form):
	var roles := [{"name":"An","level":17,"faction":9},{"name":"Bình","level":101,"faction":99}]
	form.factions = {"9":{"Name":"Phái A","Elemental":3}}
	form.display("roster",roles)
	var picker = form.picker
	var slots:Array = picker.slots
	assert(picker.visible and slots.size()==4 and picker.selected==0)
	assert(slots[0].button.button_pressed and not slots[1].button.button_pressed)
	assert(slots[0].title.text=="An" and slots[0].level.text=="17")
	assert(slots[0].school.text=="Phái A" and slots[0].school.get_theme_color("font_color")==Color("8abdff"))
	assert(slots[1].school.text=="" and slots[1].school.get_theme_color("font_color")==Color.WHITE)
	assert(not slots[2].title.visible and slots[2].button.text=="Tạo mới")
	slots[1].button.pressed.emit()
	assert(picker.selected==1 and not slots[0].button.button_pressed and slots[1].button.button_pressed)
	assert(form.drain().is_empty())
	form.button.pressed.emit()
	assert(form.drain()==[{"op":"select","index":1}])
	slots[3].button.pressed.emit()
	assert(form.drain()==[{"op":"new_role"}] and picker.selected==1)
	form.display("roster",roles+roles+roles)
	assert(picker.count==4 and not picker.select(4) and not picker.select(-1))
	slots[3].button.pressed.emit()
	assert(picker.selected==3 and form.drain().is_empty())
	form.display("roster",roles)
	assert(picker.selected==0 and not slots[3].button.button_pressed and not slots[3].level.visible)
	form.display("creation",[])
	assert(not picker.visible and picker.selected==-1)
	check_intro(form)

static func check_intro(form):
	var picker = form.picker
	var sheet := ImageTexture.create_from_image(Image.create(48,8,false,Image.FORMAT_RGBA8))
	var other := ImageTexture.create_from_image(Image.create(48,8,false,Image.FORMAT_RGBA8))
	var clip := {"frames":[],"start":2,"stop":5,"scale":2,"first":4.0,"repeat":2.0}
	for i in 6:
		clip.frames.append([8*i,0,8,8,-8,-24])
	picker.sheets = [sheet,other]
	picker.intros = [clip,clip]
	var roles := [{"name":"Nam","level":1,"sex":0},{"name":"Nữ","level":1,"sex":1}]
	form.display("roster",roles+roles)
	var model = picker.model
	assert(model.texture==sheet and model.pose==0)
	model.advance(3.99)
	assert(model.pose==5 and model.region_rect==Rect2(40,0,8,8))
	picker.select(2)
	assert(model.pose==5)
	model.advance(0.01)
	assert(model.pose==2)
	model.advance(1.99)
	assert(model.pose==4)
	model.advance(0.01)
	assert(model.pose==2)
	picker.select(1)
	assert(model.texture==other and model.pose==0)
	form.display("entering",roles)
	assert(picker.sheets.is_empty() and picker.intros.is_empty())
	assert(model.texture==null and not model.is_processing())
