extends SceneTree

const Sheet = preload("res://src/ui/admin_sheet.gd")
const View = preload("res://src/ui/view.gd")
const Commands = preload("res://src/infra/platform/admin_commands.gd")
const Session = preload("res://src/infra/network/session.gd")

class Offline extends "res://src/infra/network/driver/session.gd":
	var frames := 0
	var capture := PackedByteArray()
	func write_frame(_packet:PackedByteArray) -> Error:
		frames += 1
		capture = _packet.duplicate()
		return OK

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
	click(panel.entries.get_child(1).get_child(1))
	assert(panel.command.text=="Next")
	panel.refresh(data,true)
	assert(panel.command.text=="Next")
	# An operator list: markup, long wrapped rows and damaged files.
	var path := "user://test-gm-commands.json"
	var source := [["Alpha <color=#fff133>id</color>","Mô tả [0-10] <color=green>xanh</color>. "+"dài ".repeat(120)],["Beta","Ngắn"]]
	for bad in ["","{","{}","[1]","[[\"a\"]]","[[\" \",\"b\"]]","[[\"a\",1]]"]:
		FileAccess.open(path,FileAccess.WRITE).store_string(bad)
		assert(Commands.rows(path).is_empty(),bad)
	assert(Commands.rows("user://missing-gm.json").is_empty())
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(source))
	var listed:Array = Commands.rows(path)
	DirAccess.remove_absolute(path)
	panel.populate(listed)
	for i in 4:
		await process_frame
	var top:Control = panel.entries.get_child(0)
	var column:Control = top.get_child(0)
	assert(column.get_child(0).get_parsed_text()=="Alpha id")
	assert(column.get_child(1).get_parsed_text().begins_with("Mô tả [0-10] xanh. dài"))
	assert(top.size.y>180 and column.size.y>=column.get_child(1).get_content_height() and panel.entries.size.x<=panel.scroll.size.x)
	assert(panel.entries.get_child(1).size.y>=90 and panel.entries.get_child(1).position.y>=top.size.y+30)
	click(top.get_child(1))
	assert(panel.command.text=="Alpha")
	panel.command.text = "Next"
	panel.populate(fake)
	panel.command.text = " "
	click(panel.submit)
	assert(panel.refresh(data,false)==[Sheet.UNAVAILABLE])
	panel.command.clear()
	click(panel.submit)
	assert(panel.pending==[""])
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
		state.gm_help = [["Alpha","One"],["Beta","Two"]]
		ui.request_admin()
		ui.sync_admin(state)
		assert(ui.admin_visible()==(grant==1))
		if grant==1:
			assert(ui.admin_sheet.entries.get_child_count()==2)
			ui.admin_sheet.command.text = "fixture"
			ui.admin_sheet.request()
			ui.sync_admin(state)
			assert(ui.admin_visible() and ui.admin_sheet.pending.is_empty())
		assert(ui.drain().is_empty() and not driver.frames)
	ui.admin_sheet.request()
	ui.sync_admin({"phase":"loading_region","gm_auth":1})
	assert(not ui.admin_visible() and not ui.admin_sheet.command.text and not driver.frames)
	# In-memory transport and synthetic parameters only.
	driver.local_envelope = {"table":"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_/.",
		"salt":"test-stub","vector":"0123456789abcdef"}
	driver.character[43] = 1
	var state := session.snapshot()
	assert(state.editor_ready and not state.has("local_envelope"))
	ui.sync_admin(state)
	ui.request_admin()
	ui.sync_admin(state)
	assert(ui.admin_visible())
	ui.admin_sheet.command.text = "Thử 42"
	ui.admin_sheet.request()
	ui.sync_admin(state)
	var batch := ui.drain()
	assert(batch.size()==1 and batch[0].op=="submit_editor")
	var flow = preload("res://src/flow/session_rules.gd").new()
	flow.observe(state)
	var item:Dictionary = batch[0]
	assert(flow.decide(item)=="submit_editor")
	flow.role += 1
	assert(flow.decide(item).is_empty())
	driver.character[43] = 0
	await session.perform("submit_editor",item)
	assert(not driver.frames)
	driver.character[43] = 1
	driver.role_id = 8
	await session.perform("submit_editor",item)
	assert(not driver.frames)
	driver.role_id = 7
	driver.transfer = true
	assert(not driver.send_editor(item))
	driver.transfer = false
	assert(not driver.send_editor({"role":7,"text":"X".repeat(131061)}))
	await session.perform("submit_editor",item)
	assert(driver.frames==1)
	var packet:PackedByteArray = driver.capture
	preload("res://tests/social_wire.gd").mask_range(packet,0,packet.size(),driver.Wire.MASK)
	assert(packet.decode_u16(4)==50000 and packet.decode_u32(0)==packet.size()-4)
	assert(driver.Envelope.decrypt(packet.slice(11),driver.local_envelope)=="Thử 42".to_utf8_buffer())
	assert(ui.drain().is_empty())
	ui.admin_sheet.request()
	ui.sync_admin({"phase":"playing","gm_auth":1,"role":8,"editor_ready":true})
	assert(not ui.admin_visible() and ui.drain().is_empty())
	session.free()
	ui.free()
	print("PASS restricted sheet with offline controls and synthetic transport")
	quit()
