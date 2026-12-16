extends RefCounted

static func run(root,transport,wire,view_type):
	var driver = transport.new()
	driver.active = true
	driver.role_id = 9
	driver.role_name = "Leader"
	driver.character = {1:9,6:24,7:300,8:0,38:1,39:1}
	var ui = view_type.new()
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Leader"})
	ui.layout(Vector2(1280,720))
	ui.drain()
	team(ui,driver,wire)
	family(ui,driver,wire)
	guild(ui,driver,wire)
	map_windows(driver,wire)
	ui.free()
	driver.free()

static func press(root,point:Vector2,down:bool):
	var click := InputEventMouseButton.new()
	click.position = point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	root.push_input(click,true)

static func team(ui,driver,wire):
	var modal = ui.team.dialog
	var root = ui.get_viewport()
	driver.ingest(wire.frame(50016,"4:12:River"))
	ui.team.receive(driver.team.snapshot())
	var center:Vector2 = modal.accept.get_global_rect().get_center()
	press(root,center,true)
	driver.ingest(wire.frame(50016,"5:13:Peak"))
	ui.team.receive(driver.team.snapshot())
	press(root,center,false)
	assert(not ui.drain() and modal.visible and "[Peak]" in modal.rich.get_parsed_text())
	for action in ["decline","accept"]:
		var target = modal.cancel if action=="decline" else modal.accept
		for down in [true,false]:
			press(root,target.get_global_rect().get_center(),down)
		var response = ui.drain().pop_front()
		assert(response.action==action and not modal.visible)
		driver.send_team(action,response.other,response.invitation)
		assert(wire.sent(driver)==([50019,"13|-1|0"] if action=="decline" else [50018,"-1|4"]))
		ui.team.receive(driver.team.snapshot())
	assert(not modal.visible and not driver.frames)
	print("PASS invitation replacement during press, cancel then accept with original IDs")
	driver.ingest(wire.frame(50017,"4"))
	driver.ingest(wire.frame(50020,driver.Proto.encode("team_info",{1:4,2:9,3:[{2:9,3:"Leader"}]})))
	driver.ingest(wire.frame(50027,driver.Proto.encode("role_data_mini",{2:11,3:"Peer"})))
	var box = ui.team
	box.receive(driver.team.snapshot())
	box.select_tab(1)
	box.list.get_child(0).approve.pressed.emit()
	var answer = ui.drain().pop_front()
	driver.send_team(answer.action,answer.other)
	assert(wire.sent(driver)==[50018,"11|4"])
	box.list.get_child(0).reject.pressed.emit()
	answer = ui.drain().pop_front()
	driver.send_team(answer.action,answer.other)
	assert(wire.sent(driver)==[50019,"-1|11|1"])
	driver.ingest(wire.frame(50025,""))
	driver.tips.clear()
	driver.send_team(answer.action,answer.other)
	assert(not driver.frames and driver.tips.pop_front()=="Bạn chưa có nhóm, không thể thêm thành viên vào!")
	box.choose("close",-1)
	answer = ui.drain().pop_front()
	driver.send_team(answer.action,answer.other)
	assert(not driver.team.panel_open)
	print("PASS team request buttons, leave before dispatch and close")

static func family(ui,driver,wire):
	var box = ui.family
	box.receive({"mode":"create"})
	box.creator.text = "Lotus"
	box.receive({"mode":"create"})
	assert(box.creator.text=="Lotus")
	box.cancel.pressed.emit()
	assert(not box.panel.visible and not ui.drain())
	var records := PackedByteArray()
	driver.Proto.append_value(records,1,"family_info",{1:11,2:"First",7:4})
	driver.ingest(wire.frame(50085,records))
	box.receive(driver.family.snapshot())
	box.submit.pressed.emit()
	assert(box.popup.dialog.visible)
	driver.ingest(wire.frame(50085,PackedByteArray()))
	assert(not driver.family.pending)
	box.popup.dialog.accept.pressed.emit()
	driver.send_family(ui.drain().pop_front())
	assert(wire.sent(driver)==[50083,"9:11"])
	box.close.pressed.emit()
	driver.send_family(ui.drain().pop_front())
	driver.ingest(wire.frame(50085,PackedByteArray()))
	box.receive(driver.family.snapshot())
	assert(box.panel.visible and not box.rows.item_count)
	box.close.pressed.emit()
	driver.send_family(ui.drain().pop_front())
	driver.character[8] = 11
	var data := {1:11,2:"First",5:"Draft",7:[{1:9,2:"Leader",4:1}]}
	var packet = wire.frame(50092,driver.Proto.encode("family",data))
	driver.ingest(packet)
	box.receive(driver.family.snapshot().merged({"rank":1,"role":9}))
	box.choose("notice")
	box.editor.text = "Editing"
	driver.ingest(packet)
	assert(not driver.family.pending and box.editor.text=="Editing")
	box.close.pressed.emit()
	driver.send_family(ui.drain().pop_front())
	assert(not driver.family.roster and not driver.frames)
	print("PASS duplicate family opens preserve input, confirmation and member data until dismissal")

static func guild(ui,driver,wire):
	var box = ui.guild
	box.receive({"create":true})
	box.name_box.text = "River"
	box.receive({"create":true})
	assert(box.name_box.text=="River")
	box.close.pressed.emit()
	var info = driver.Proto.encode("guild_infomation",{1:24,2:"River",7:900,8:65,10:15,12:"Leader"})
	driver.ingest(wire.frame(50101,info))
	var home = driver.guild.snapshot().merged({7:"900",9:"0",10:"15","silver":300,"family_rank":1,"rank":1})
	for key in ["members","shares","vote","land"]:
		box.receive(home)
		assert(box.panel.visible and box.summary.visible)
		if key=="members":
			box.members.pressed.emit()
		else:
			box.actions.get_child(["shares","vote","land"].find(key)).pressed.emit()
		driver.send_guild(ui.drain().pop_front())
		var code:int = {"members":50102,"shares":50115,"vote":50105,"land":50109}[key]
		assert(wire.sent(driver)[0]==code)
		assert(box.panel.visible==(key=="land"))
		var model:String = {"members":"guild_member_data","shares":"guild_share_info","vote":"guild_vote_info","land":"territory_info"}[key]
		driver.ingest(wire.frame(code,driver.Proto.encode(model,{})))
		box.receive(driver.guild.snapshot())
		assert(box.panel.visible and not box.summary.visible and not box.tools.visible)
		var child = box.land if key=="land" else box.list if key=="members" else box.board
		assert(child.visible)
		child.close.pressed.emit()
		driver.send_guild(ui.drain().pop_front())
		assert(not box.panel.visible and wire.sent(driver)==[50101,"9:24"])
	box.receive(home)
	box.edit("donate")
	box.donation.pressed.emit()
	box.numbers.dialog.edit.text = "10"
	box.numbers.dialog.accept.pressed.emit()
	box.submit()
	box.numbers.dialog.cancel.pressed.emit()
	assert(not ui.drain() and box.prompt.visible and not box.donation.disabled and box.donation.text=="10")
	box.cancel.pressed.emit()
	driver.send_guild(ui.drain().pop_front())
	assert(not box.panel.visible and wire.sent(driver)==[50101,"9:24"])
	print("PASS guild child boundaries, confirmation cancel and home query on close")

static func map_windows(driver,wire):
	driver.ingest(wire.frame(50017,"5"))
	var members = wire.frame(50020,driver.Proto.encode("team_info",{1:5,2:9,3:[{2:9,3:"Leader"}]}))
	var home = wire.frame(50092,driver.Proto.encode("family",{1:11,2:"First"}))
	driver.ingest(members+home)
	driver.team.snapshot()
	driver.family.snapshot()
	assert(driver.team.panel_open and driver.family.roster and driver.guild.info)
	driver.map_change(driver.Proto.encode("scmap_change",{1:9,3:4,4:300,5:400,7:2}))
	assert(driver.team.panel_open and driver.family.roster and driver.guild.info)
	driver.map_change(driver.Proto.encode("scmap_change",{1:9,3:4,4:300,5:400,7:-1}))
	assert(not driver.team.panel_open and not driver.family.roster and not driver.guild.info)
	var state = driver.team.snapshot()
	assert(state.id==5 and state.leader==9 and state.members.has(9))
	driver.active = true
	driver.ingest(members+home)
	assert(driver.team.snapshot().show_team and driver.family.snapshot().mode=="roster")
	print("PASS social windows dismiss on successful map change, preserve team and reopen")
