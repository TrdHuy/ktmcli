extends SceneTree

const View = preload("res://src/ui/view.gd")
const Dialog = preload("res://src/flow/client_dialog.gd")

func _initialize():
	verify.call_deferred()

func tap(x:int,y:int,ratio:=1.5):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = Vector2(x,y)/ratio
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	root.size = Vector2i(1280,720)
	var ui := View.new()
	root.add_child(ui)
	var art := OS.get_environment("LOGIN_ART")
	var image := Image.load_from_file(art) if art else Image.create(1024,816,false,Image.FORMAT_RGBA8)
	assert(image.get_size()==Vector2i(1024,816))
	ui.startup.hide()
	ui.open({"login_controls":ImageTexture.create_from_image(image)})
	var session := {"phase":"guest","role":0,"name":"","enabled":true,"failure":"Thử lại"}
	ui.show_session(session)
	assert(not ui.hint.text and Dialog.session(session.phase,session.failure).content==session.failure)
	for phase in ["guest","lost","authenticating","servers","roster","creation","loading_villages"]:
		ui.show_session({"phase":phase,"role":0,"name":"","enabled":true,"servers":[],"recent":{}})
		assert(not ui.in_scene and not ui.hud.visible and not ui.layers.underlay.visible,phase)
		assert(ui.login_scene.visible and not ui.button.visible,phase)
	for phase in ["playing","loading_region","disconnected","reconnecting"]:
		ui.show_session({"phase":phase,"role":0,"name":"","enabled":true,"servers":[],"recent":{}})
		assert(ui.in_scene and ui.hud.visible and ui.layers.underlay.visible,phase)
	ui.show_session(session)
	session.erase("failure")
	ui.layout(Vector2(1280,720))
	await process_frame
	var access = ui.access
	var form = ui.form.form
	assert(form.user.max_length==0 and form.password.secret)
	assert(form.sign_in.get_global_rect().get_center().distance_to(Vector2(960,702)/1.5)<1)
	for pair in [[545,812,"register"],[656,661,"recover"]]:
		tap(536,pair[0])
		await process_frame
		assert(access.mode==pair[2])
		if pair[2]=="register":
			assert(access.stack.get_child(1)==access.entries.password)
			assert(access.scroll.get_v_scroll_bar().max_value>405)
		tap(960,pair[1])
		assert(access.events.pop_front().action==pair[2])
		tap(536,435)
		assert(access.events.pop_front().action=="cancel" and not access.modal.visible)
	form.user.text = "sample"
	form.password.text = "fixture"
	tap(960,702)
	assert(form.drain()==[{"op":"login","user":"sample","password":"fixture","remember":true}])
	tap(536,656)
	access.entries.user.text = "sample01"
	access.entries.email.text = "sample@example.org"
	access.render({"page":"replace"})
	assert(not access.entries.user.visible and not access.entries.email.visible)
	assert(access.entries.password.visible and access.entries.repeat_password.visible)
	access.set_busy(true)
	access.confirm()
	assert(not access.events and not access.entries.password.editable)
	access.set_busy(false)
	access.confirm()
	assert(access.events.pop_front().fields.user=="sample01")
	tap(536,656)
	assert(access.mode=="recover" and access.entries.email.visible and not access.entries.password.visible)
	tap(536,435)
	var servers = ui.servers
	var rows := []
	for i in 12:
		rows.append({"id":i+1,"status":["Tốt","Bảo trì","Đầy","Bận"][i%4],"name":"Server %d"%i,"message":"Test"})
	session.phase = "servers"
	session.recent = 1
	session.servers = [{"title":"Máy chủ đề cử","rows":rows.slice(0,2)},{"title":"Cụm 1 - 10","rows":rows}]
	ui.show_session(session)
	await process_frame
	assert(not form.login.is_visible_in_tree() and not form.password.text)
	var title:Label = servers.list.get_child(0)
	assert(title.get_theme_font_size("font_size")==30 and title.size==Vector2(469,51))
	var status = servers.list.get_child(1)
	assert(status.get_child_count()==2 and status.get_child(0).text=="Trạng thái: ")
	assert(status.get_child(0).get_theme_color("font_color")==Color.WHITE)
	assert(status.get_child(1).text=="Tốt" and status.get_child(1).get_theme_color("font_color")==Color.GREEN)
	tap(960,798)
	assert(servers.drain()==[{"op":"server","id":1}])
	tap(1262,597)
	await process_frame
	assert(servers.selected==0 and servers.list.get_child_count()==2)
	tap(1375,313)
	assert(servers.drain()==[{"op":"server","id":2}])
	ui.client_dialog.present(Dialog.message("Test","Lỗi",{}))
	var background:StyleBox = ui.client_dialog.panel.get_theme_stylebox("panel")
	assert(background is StyleBoxFlat and background.bg_color.a==1.0)
	tap(960,665)
	assert(not ui.client_dialog.visible)
	tap(865,313)
	assert(servers.drain()==[{"op":"server","id":1}])
	tap(421,390)
	assert(servers.selected==1 and servers.list.get_child_count()==10)
	assert(servers.tabs.get_child(1).button_pressed and not servers.tabs.get_child(0).button_pressed)
	for i in 4:
		var realm = servers.list.get_child(i)
		var name_label:Label = realm.get_child(1)
		assert(name_label.get_theme_font_size("font_size")==24 and name_label.get_theme_font("font") is FontVariation)
		assert(name_label.get_theme_color("font_color").is_equal_approx(Color(0.9758545,1,0.6745283)))
		assert(realm.get_child(2).text=="Test" and realm.get_child(2).get_theme_font_size("font_size")==24)
		var texture = realm.get_child(0).texture
		assert(texture.region.position.x==[818,917,884,851][i])
	tap(1375,743)
	assert(servers.drain()==[{"op":"server","id":10}])
	tap(73,73)
	assert(servers.drain()==[{"op":"back_login"}])
	session.recent = 20
	ui.show_session(session)
	assert(servers.selected==0 and servers.list.get_child_count()==2)
	# A 16:10 viewport adds logical height while keeping the controls centered.
	root.size = Vector2i(1280,800)
	ui.layout(Vector2(1280,800))
	session.phase = "guest"
	ui.show_session(session)
	await process_frame
	tap(960,497)
	assert(form.user.has_focus())
	tap(960,595)
	assert(form.password.has_focus())
	tap(960,762)
	assert(form.drain().pop_front().op=="login")
	session.phase = "servers"
	session.recent = 1
	ui.show_session(session)
	tap(960,858)
	assert(servers.drain()==[{"op":"server","id":1}])
	tap(1262,657)
	tap(865,373)
	tap(1375,373)
	assert(servers.drain()==[{"op":"server","id":1},{"op":"server","id":2}])
	ui.free()
	print("PASS login panels, recovery, recent, groups, statuses and tap positions")
	quit()
