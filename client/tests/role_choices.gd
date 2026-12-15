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
