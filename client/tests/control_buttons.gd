extends RefCounted

static func run(root,ui,flow):
	root.add_child(ui)
	var texture := ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	ui.open({"bottom_base":texture,"Bottom_Icon_TuiDo":texture,"cham":texture,
		"Btn_GM":texture,"Brn_ngua2":texture,"btn_auto":texture})
	assert(ui.bottom.admin.icon==texture and ui.auto_panel.launch.icon==texture)
	ui.set_riding(true)
	assert(ui.mount.icon==texture and ui.mount.text=="" and ui.mount.tooltip_text=="Xuống ngựa")
	assert(ui.menu_skins.bag.picture==texture and ui.menu_skins.bag.background==texture)
	assert(ui.menu_skins.bag.dot==texture and not ui.menu_skins.nearby.background)
	ui.startup.hide()
	ui.cover.hide()
	ui.settings.show()
	ui.auto_panel.show()
	ui.bottom.show()
	ui.update_launchers()
	var bar = ui.bottom
	var symbols := ["settings","friends","guild","book","people","mail","bag","profile","skills","crafting"]
	bar.select(true,true)
	for action in [4,3,0,1,2]:
		for i in symbols.size():
			bar.change_button_state(i+5,action)
		ui.draw_state({})
		for key in symbols:
			assert(ui.shortcuts[key].visible==(action!=1))
			assert(ui.shortcuts[key].disabled==(action in [1,3]))
			assert(ui.menu_skins[key].marked==(action==4))
		assert(ui.family.launch.visible and not ui.family.launch.disabled)
		assert(not ui.menu_skins.family.marked)
		bar.bag.pressed.emit()
		assert(bar.drain()==([] if action in [1,3] else [{"op":"open_bag"}]))
	ui.drain()
	for key in symbols+["family"]:
		if key=="people":
			continue
		ui.shortcuts[key].pressed.emit()
		var actions:Array = ui.drain()
		var op:String = {"bag":"open_bag","skills":"tree","crafting":"production"}.get(key,key)
		assert(actions.size()==1 and actions.front().op==op)
	ui.shortcuts.people.pressed.emit()
	assert(ui.people.panel.visible and ui.people.tab=="search" and not ui.drain())
	ui.people.panel.hide()
	# Only the top menu is wired to network state changes.
	ui.top_functions.apply({11:1})
	bar.change_button_state(11,99)
	bar.change_button_state(15,1)
	bar.change_button_state(4,3)
	ui.draw_state({})
	assert(ui.bag_at(bar.cells.bag.get_center()) and not bar.bag.disabled)
	assert(ui.family.launch.visible and not bar.admin.visible)
	for op in ["open_bag","open_admin"]:
		assert(flow.decide({"op":op})=="")
	flow.phase = "playing"
	for op in ["open_bag","open_admin"]:
		assert(flow.decide({"op":op})==op)
	for shown in [false,true]:
		bar.select(shown,true)
		bar.authorize(1)
		bar.layout(Vector2(2230,1080),0,0)
		assert(bar.admin.visible and bar.admin.get_rect().get_center()==Vector2(60,805))
		assert(bar.mount_area.get_center()==Vector2(1493,868))
		assert(bar.config_area.get_center()==Vector2(1531,994))
		bar.admin.pressed.emit()
		assert(bar.drain()==[{"op":"open_admin"}])
		bar.admin.pressed.emit()
		bar.authorize(2)
		bar.admin.pressed.emit()
		assert(not bar.admin.visible and not bar.drain())
	bar.change_button_state(11,1)
	bar.authorize(1)
	bar.reset()
	assert(not bar.authorized and not bar.controls and bar.states.is_empty())
	ui.free()
	print("PASS control actions, fixed launchers, role gate, menu reset and bag dispatch")

static func mock(root,ui,Session,Transport,Wire):
	var session = Session.new()
	session.driver.free()
	var driver = Transport.new()
	session.driver = driver
	root.add_child(session)
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.cover.hide()
	ui.settings.show()
	ui.bottom.show()
	ui.update_launchers()
	ui.drain()
	driver.active = true
	driver.role_id = 9
	session.phase = "playing"
	for grant in [0,2,1,0]:
		var data:PackedByteArray = driver.Proto.encode("role_data",{1:9,2:"Self",43:grant})
		driver.character = driver.Proto.decode("role_data",data)
		var state:Dictionary = session.snapshot()
		ui.bottom.sync_access(state)
		assert(state.gm_auth==grant and ui.bottom.admin.visible==(grant==1))
		ui.bottom.admin.pressed.emit()
		assert(ui.drain()==([{"op":"open_admin"}] if grant==1 else []))
		assert(not driver.frames)
	ui.bottom.sync_access({"phase":"entering","gm_auth":1})
	assert(not ui.bottom.admin.visible)
	for pressed in [true,false]:
		ui.profile.portrait_hit.button_pressed = pressed
		assert(ui.drain()==[{"op":"profile"}])
		session.perform("profile",{})
		assert(Wire.sent(driver)==[50001,"9:-1"])
		driver.ingest(Wire.frame(50001,PackedByteArray([10,2,8,45,16,1])))
		var profiles:Array = session.snapshot().profiles
		assert(profiles.size()==1)
		ui.profile.receive(profiles.front())
		assert(ui.profile.panel.visible)
		ui.profile.panel.hide()
	ui.profile.panel.show()
	ui.profile.populate({"1":{"ID":1,"Sex":0,"SpriteName":"M"}},{},0)
	ui.profile.face.pressed.emit()
	ui.profile.list.get_child(0).pressed.emit()
	var actions:Array = ui.drain()
	assert(actions==[{"op":"portrait","id":1}])
	session.perform(actions[0].op,actions[0])
	assert(Wire.sent(driver)==[50055,"1"] and driver.character[24]==0)
	driver.ingest(Wire.frame(50055,"9:1"))
	assert(driver.character[24]==1 and not driver.frames)
	ui.free()
	session.free()
	print("PASS control authority from role data, profile request and portrait acknowledgement")
