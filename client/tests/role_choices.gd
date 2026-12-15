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
	assert(model.advance(3.99)==model.Event.NONE and model.pose==1)
	for i in 4:
		model.advance(4.0/6)
	assert(model.pose==5 and model.region_rect==Rect2(40,0,8,8))
	picker.select(2)
	assert(model.pose==5)
	assert(model.advance(4.0/6)==model.Event.CIRCLE and model.pose==2)
	for i in 2:
		model.advance(2.0/3)
	assert(model.pose==4)
	assert(model.advance(2.0/3)==model.Event.NONE and model.pose==2 and model.circles==1)
	picker.select(1)
	assert(model.texture==other and model.pose==0)
	check_playback(model,sheet)
	check_role_windows(model,sheet)
	form.display("entering",roles)
	assert(picker.sheets.is_empty() and picker.intros.is_empty())
	assert(model.texture==null and not model.is_processing())

static func check_playback(model,sheet):
	var clip := {"frames":[[0,0,8,8,2,3,{"scale":2}],[8,0,4,4,6,7,{"pixel_perfect":false}]],
		"start":0,"stop":2,"scale":1,"first":2.0,"repeat":1.0,"auto_start":false,
		"loop":false,"use_origin":true,"origin":Vector2(9,12)}
	model.activate(clip,sheet)
	assert(not model.is_processing() and model.pose==-1)
	model.play()
	assert(model.pose==0 and model.native_size==Vector2(16,16))
	assert(model.advance(0.5)==model.Event.NONE and model.pose==0)
	assert(model.advance(0.5)==model.Event.NONE and model.pose==1)
	assert(model.origin==Vector2(9,12) and model.native_size==Vector2(16,16))
	assert(model.advance(1)==model.Event.FINISH and model.finished and model.pose==1)
	assert(model.advance(1)==model.Event.NONE and not model.is_processing())
	model.play()
	assert(not model.finished and model.pose==0)
	model.hide()
	model.show()
	assert(not model.is_processing())
	clip.loop = true
	clip.auto_start = true
	clip.use_origin = false
	model.hide()
	model.show()
	assert(model.is_processing() and model.origin==Vector2(2,3))
	model.advance(1)
	assert(model.origin==Vector2(6,7) and model.advance(1)==model.Event.CIRCLE)
	model.advance(0.5)
	assert(model.advance(0.5)==model.Event.CIRCLE and model.circles==2)
	model.activate({"frames":[]},sheet)
	assert(not model.is_processing() and model.pose==-1)
	print("PASS role animation enable, manual replay, native sizes, offsets, one-shot and repeat boundaries")

static func check_role_windows(model,sheet):
	# Both role prefabs leave the final frame out of the repeat window.
	for window in [[48,33,47],[35,25,34]]:
		var clip := {"frames":[],"start":window[1],"stop":window[2],"first":4.0,"repeat":2.0,"scale":2}
		for i in window[0]:
			clip.frames.append([0,0,8,8,i,-i])
		model.activate(clip,sheet)
		for i in window[0]:
			assert(model.pose==i and model.origin==Vector2(i,-i))
			model.advance(4.0/window[0])
		assert(model.circles==1 and not model.first_pass)
		for i in range(window[1],window[2]):
			assert(model.pose==i)
			model.advance(2.0/(window[2]-window[1]))
		assert(model.pose==window[1] and model.circles==1)
	print("PASS role prefab windows 48/33..46 and 35/25..33")
