extends SceneTree

const Sheet = preload("res://ui/admin_sheet.gd")
const View = preload("res://ui/view.gd")
const Session = preload("res://infra/network/session.gd")

class Offline extends "res://infra/network/driver/session.gd":
	var frames := 0
	func write_frame(_packet:PackedByteArray) -> Error:
		frames += 1
		return ERR_UNAVAILABLE

func _initialize():
	verify.call_deferred()

func click(button:Button):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)

func verify():
	var panel := Sheet.new()
	root.add_child(panel)
	var data := {"phase":"playing","gm_auth":1}
	for deny in [{},{"phase":"playing"},{"phase":"playing","gm_auth":2},{"phase":"guest","gm_auth":1}]:
		panel.refresh(deny,true)
		assert(not panel.visible)
	panel.layout(root.get_visible_rect().size)
	panel.refresh(data,true)
	var fake := [["Sample one two","First"],["Next  demo","Second"]]
	panel.populate(fake)
	await process_frame
	await process_frame
	await process_frame
	assert(panel.entries.get_child_count()==2 and panel.reflow==0)
	click(panel.entries.get_child(1).get_child(2))
	assert(panel.command.text=="Next")
	panel.refresh(data,true)
	assert(panel.command.text=="Next")
	panel.command.text = " "
	click(panel.submit)
	assert(panel.refresh(data,false)==[Sheet.UNAVAILABLE])
	panel.command.clear()
	click(panel.submit)
	assert(panel.pending==[true])
	assert(panel.refresh(data,false)==[Sheet.EMPTY])
	panel.command.text = "abc"
	click(panel.close)
	assert(not panel.visible and not panel.command.text)
	panel.refresh(data,true)
	panel.populate(fake)
	assert(panel.entries.get_child_count()==2 and not panel.command.text)
	panel.command.text = "Sample"
	panel.request()
	assert(panel.refresh({},false).is_empty() and not panel.visible and not panel.command.text)
	panel.request()
	assert(panel.pending.is_empty())
	panel.free()

	var ui := View.new()
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.cover.hide()
	ui.settings.show()
	ui.bottom.show()
	ui.update_launchers()
	ui.drain()
	var session := Session.new()
	session.driver.free()
	session.driver = Offline.new()
	root.add_child(session)
	session.phase = "playing"
	var driver = session.driver
	driver.active = true
	driver.role_id = 7
	for grant in [0,2,1,0,1]:
		var record:PackedByteArray = driver.Proto.encode("role_data",{1:7,2:"Sample",43:grant})
		driver.character = driver.Proto.decode("role_data",record)
		var state := session.snapshot()
		ui.sync_admin(state)
		ui.bottom.admin.pressed.emit()
		var events := ui.drain()
		assert(events==([{"op":"open_admin"}] if grant==1 else []))
		ui.request_admin()
		ui.sync_admin(state)
		assert(ui.admin_visible()==(grant==1))
		if grant==1:
			assert(ui.admin_sheet.entries.get_child_count()==0)
			ui.admin_sheet.command.text = "fixture"
			ui.admin_sheet.request()
			ui.sync_admin(state)
			assert(ui.admin_visible() and ui.admin_sheet.pending.is_empty())
		assert(ui.drain().is_empty() and not driver.frames)
	ui.admin_sheet.request()
	ui.sync_admin({"phase":"loading_region","gm_auth":1})
	assert(not ui.admin_visible() and not ui.admin_sheet.command.text and not driver.frames)
	session.free()
	ui.free()
	print("PASS restricted sheet with offline controls and no transport")
	quit()
