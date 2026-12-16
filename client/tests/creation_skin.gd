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
	# Only the male toggle flag determines the wire value. Repeating the
	# selected male tab leaves its header active even as that flag toggles.
	for tap in 3:
		if tap>0:
			view.tabs[0].pressed.emit()
		view.create.pressed.emit()
		assert(form.drain()==[{"op":"create","nickname":"ĐườngMôn","sex":tap%2,"village":6}])
		assert(view.tabs[0].button_pressed and view.model.texture==form.skins.male)
	view.tabs[1].pressed.emit()
	assert(not view.tabs[0].button_pressed and view.tabs[1].button_pressed)
	assert(view.model.texture==form.skins.female and form.drain().is_empty())
	view.create.pressed.emit()
	assert(form.drain()==[{"op":"create","nickname":"ĐườngMôn","sex":1,"village":6}])
	view.tabs[1].pressed.emit()
	view.create.pressed.emit()
	assert(form.drain()[0].sex==1 and view.tabs[1].button_pressed)
	view.tabs[0].pressed.emit()
	view.create.pressed.emit()
	assert(form.drain()[0].sex==0 and view.tabs[0].button_pressed)
	form.display("creation",[],[])
	view.create.pressed.emit()
	assert(form.drain()[0].village==-1)
	form.display("playing",[])
	assert(not view.visible and view.model.texture==null and not view.model.is_processing())
	assert(view.name_plate.texture==null and view.sheets.is_empty() and form.sex.selected==0)
	assert(view.field.text.is_empty() and form.skins.is_empty())

static func check_validation(form,flow,dialogs):
	flow.observe({"phase":"creation"})
	form.display("creation",[])
	for sample in [["","Hãy nhập"],["Ký tự!","đặc biệt"],["HàNội","tối thiểu"],["0123456789012","tối đa"],["HàNội1","tân thủ thôn"]]:
		form.nickname.text = sample[0]
		form.submit()
		assert(flow.decide(form.drain()[0])=="invalid" and flow.phase=="creation")
		assert(flow.issue.contains(sample[1]) and form.nickname.text==sample[0])
		assert(flow.issue_title==("Lỗi" if sample[1]=="tân thủ thôn" else "Lỗi nhập liệu"))
	for text in ["HàNội1","012345678901"]:
		flow.observe({"phase":"creation"})
		form.display("creation",[],[{"id":17,"label":"A"},{"id":18,"label":"B"}])
		form.nickname.text = text
		form.submit()
		var intent:Dictionary = form.drain()[0]
		assert(intent.village==17 and intent.nickname==text and flow.decide(intent)=="create")
	var pending:Dictionary = dialogs.session("creating")
	assert(pending.content=="Đang khởi tạo nhân vật..." and pending.ok==null and pending.cancel==null)
	assert(dialogs.session("entering").content=="Đang vào game...")
	print("PASS creation tab, validation order, village and waiting messages")
