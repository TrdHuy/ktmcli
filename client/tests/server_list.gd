extends RefCounted

static func run(root,Session,Transport,Servers,Dialog):
	var session = Session.new()
	session.driver.free()
	var driver = Transport.new()
	session.driver = driver
	root.add_child(session)
	var panel = Servers.new()
	root.add_child(panel)
	var record := {2:2,5:"A",7:4}
	var group:PackedByteArray = driver.Proto.encode("buff_server_list_data_ex",{1:[record]})
	var recommended:PackedByteArray = driver.Proto.encode("buff_server_list_data_ex",{2:[record]})
	for response in [recommended,group,PackedByteArray(),PackedByteArray([255]),recommended]:
		driver.payload = response
		await session.perform("login",{"user":"fixture","password":"mock"})
		var state:Dictionary = session.snapshot()
		assert(state.phase=="servers")
		panel.open(state)
		var dialog:Dictionary = Dialog.session(state.phase,state.failure)
		if response==recommended:
			assert(not dialog and panel.selected==0 and panel.list.get_child_count()==1)
			assert(panel.group.visible and not driver.verified_account.is_empty())
		else:
			assert(dialog.title=="Lỗi đăng nhập" and panel.back.visible)
			assert(dialog.content.contains("tải danh sách" if response.is_empty() else "bảo trì"))
			assert(not driver.verified_account and not state.servers and not panel.group.visible)
			assert(not panel.list.get_child_count() and not panel.tabs.get_child_count())
		panel.back.pressed.emit()
		assert(panel.drain()==[{"op":"back_login"}])
		await session.perform("back_login",{})
		assert(session.phase=="guest" and not driver.verified_account and not driver.failure)
		assert(not driver.directory.groups and not driver.directory.failure)
	panel.free()
	session.free()
	print("PASS recommended servers, unavailable list, stale rows and back to sign in")
