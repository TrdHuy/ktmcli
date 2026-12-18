extends RefCounted

static func run(root, menu, service, codec):
	var view = menu.new()
	root.add_child(view)
	view.show()
	var guild = service.new()
	var role := {1:9,6:24,7:60000,38:1,39:1}
	var tips := []
	for membership in [-1,0,24]:
		view.launch.pressed.emit()
		var open = view.events.pop_front()
		var packet:Array = guild.request(open,{1:9,6:membership},tips)
		if membership<=0:
			assert(packet.is_empty() and tips.pop_front()=="Bạn chưa có bang hội!")
		else:
			assert(packet==[50101,"9:24"] and tips.is_empty())
	assert(guild.request({"action":"leave_list"},{1:9,6:0},tips).is_empty() and tips.is_empty())
	print("PASS guild launcher checks membership before opening and preserves silent child refresh")
	var schools := {"7":{"Name":"Water","Elemental":3}}
	view.receive({"create":true})
	view.name_box.text = "  River   Group "
	view.create.pressed.emit()
	assert(view.events.pop_front().title=="River Group")
	var info = codec.encode("guild_infomation",{1:24,2:"River",7:50,10:1,12:"Lead"})
	guild.receive(50101,info,role,[])
	var home = guild.snapshot().merged({7:"50",9:"0",10:"1","silver":60000,"rank":0,"family_rank":0})
	view.receive(home)
	for i in range(1,5):
		assert(not view.tools.get_child(i).visible)
	view.close.pressed.emit()
	home.rank = 2
	home.family_rank = 1
	home.info[10] = 2
	view.receive(home)
	for i in range(1,5):
		assert(view.tools.get_child(i).visible)
	view.edit("slogan")
	view.value.text = "   "
	view.submit()
	assert(view.prompt.visible and view.events.is_empty())
	view.value.text = " A  B "
	view.submit()
	assert(view.events.pop_front().title=="A B")
	view.edit("donate")
	assert(view.send.disabled)
	view.donation.pressed.emit()
	view.numbers.dialog.edit.text = "60001"
	view.numbers.dialog.edit.text_changed.emit("60001")
	assert(view.numbers.dialog.edit.text=="60000" and not view.numbers.dialog.events and view.events.is_empty())
	view.numbers.dialog.edit.text = "50000"
	view.numbers.dialog.accept.pressed.emit()
	view.submit()
	assert("5 Vạn" in view.numbers.dialog.content.text and not view.events)
	view.submit()
	assert(not view.events)
	view.numbers.dialog.accept.pressed.emit()
	assert(guild.request(view.events.pop_front(),role,[])==[50108,"9:24:50000"])
	view.receive({"donated":50050,"amount":"5 Vạn 50","silver":10000})
	assert(view.donation.text=="0" and view.send.disabled and not view.donation.disabled)
	view.cancel.pressed.emit()
	assert(guild.request(view.events.pop_front(),role,[])==[50101,"9:24"])

	var peer := {1:22,2:"Peer",3:7,4:3,5:37,9:"Lotus",11:1,13:89,14:2}
	var data := {1:[{1:33,2:"Lotus",3:2,4:123456}],2:[{1:9,2:"Me"},peer],3:1,4:2}
	guild.receive(50102,codec.encode("guild_member_data",data),role,[])
	view.receive(guild.snapshot(),schools)
	var roster = view.list
	roster.kick.pressed.emit()
	assert(roster.popup.dialog.visible and "[Lotus]" in roster.popup.dialog.rich.get_parsed_text())
	roster.popup.dialog.cancel.pressed.emit()
	assert(not roster.popup.dialog.visible and not roster.events)
	roster.kick.pressed.emit()
	roster.display(roster.view,schools)
	roster.popup.dialog.accept.pressed.emit()
	assert(not roster.events and not roster.popup.dialog.visible)
	roster.kick.pressed.emit()
	roster.popup.dialog.accept.pressed.emit()
	assert(guild.request(roster.events.pop_front(),role,[])==[50104,"24:33"])
	assert("123.456" in roster.families.get_item_text(0))
	assert("Water" in roster.players.get_item_text(1) and "[OFF]" in roster.players.get_item_text(0))
	roster.players.buttons[1].pressed.emit()
	assert(roster.options.visible and not roster.picker.visible)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(-1,-1)
	roster._input(press)
	assert(roster.outside.delay<0)
	roster.outside.opened = -1
	roster._input(press)
	roster._process(0.05)
	assert(roster.options.visible)
	roster._process(0.06)
	assert(not roster.options.visible and not roster.selected and not roster.events)
	roster.players.buttons[1].pressed.emit()
	roster.outside.opened = -1
	roster._input(press)
	roster.players.buttons[1].pressed.emit()
	roster._process(0.2)
	assert(roster.options.visible and roster.selected[1]==22)
	roster.change.pressed.emit()
	assert(roster.picker.visible and roster.ranks.item_count==4)
	roster.confirm.pressed.emit()
	assert(guild.request(roster.events.pop_front(),role,[])==[50103,"22:2"])
	roster.close.pressed.emit()
	assert(guild.request(roster.events.pop_front(),role,[])==[50101,"9:24"])

	role[38] = 2
	guild.receive(50102,codec.encode("guild_member_data",data),role,[])
	view.receive(guild.snapshot(),schools)
	roster.ask()
	assert(roster.events.is_empty() and "bang chủ" in roster.heading.text)
	roster.select(1)
	roster.change.pressed.emit()
	assert(roster.ranks.item_count==3 and roster.ranks.get_selected_id()==3)
	roster.cancel()
	roster.close.pressed.emit()
	assert(guild.request(roster.events.pop_front(),role,[])==[50101,"9:24"])
	role[38] = 1
	var ballot := {1:7,2:"A",3:"B",5:[{1:5,2:"Guest"},peer],6:2,7:1}
	guild.receive(50105,codec.encode("guild_vote_info",ballot),role,[])
	view.receive(guild.snapshot(),schools)
	var board = view.board
	assert("Guest" in board.detail.text)
	board.rows.buttons[1].pressed.emit()
	assert("Peer" in board.detail.text and "89" in board.detail.text and board.school.text=="Water")
	board.vote.pressed.emit()
	assert(guild.request(board.events.pop_front(),role,[])==[50107,"9:24:22"])
	board.page(1)
	board.page(1)
	assert(board.events.size()==1 and guild.request(board.events.pop_front(),role,[])==[50105,"9:24:2"])
	board.close.pressed.emit()
	assert(guild.request(board.events.pop_front(),role,[])==[50101,"9:24"])
	guild.receive(50115,codec.encode("guild_share_info",{1:1,2:1,3:[{1:1,4:"A",7:5.129,8:"Test",9:1}]}),role,[])
	view.receive(guild.snapshot())
	assert(board.offices.visible and not board.vote.visible)
	board.offices.pressed.emit()
	assert(guild.request(board.events.pop_front(),role,[])==[50106,"9:24"])
	guild.receive(50106,codec.encode("office_rank_info",{1:-3,2:[{2:"Peer",3:"A",4:"B"}]}),role,[])
	view.receive(guild.snapshot())
	assert("0" in board.heading.text and not board.offices.visible)
	board.close.pressed.emit()
	assert(guild.request(board.events.pop_front(),role,[])==[50101,"9:24"])

	var land = view.land
	view.actions.get_child(2).pressed.emit()
	assert(land.visible and not land.current and not land.change.visible)
	assert(guild.request(view.events.pop_front(),role,[])==[50109,"24"])
	guild.receive(50109,codec.encode("territory_info",{1:2,2:[{2:1,3:"A",6:2,8:1},{2:6,3:"B",6:4}]}),role,[])
	view.receive(guild.snapshot())
	land.change.pressed.emit()
	assert(land.popup.dialog.visible and land.castle.disabled)
	land.select(1)
	assert(not land.popup.dialog.visible and not land.castle.disabled)
	land.change.pressed.emit()
	land.popup.dialog.edit.text = "5"
	land.popup.dialog.accept.pressed.emit()
	assert(guild.request(land.events.pop_front(),role,[])==[50111,"24:6:5"])
	land.ask()
	assert(land.popup.dialog.visible and "[B]" in land.popup.dialog.rich.get_parsed_text())
	land.popup.dialog.cancel.pressed.emit()
	assert(not land.popup.dialog.visible and land.events.is_empty())
	land.ask()
	land.popup.dialog.accept.pressed.emit()
	assert(guild.request(land.events.pop_front(),role,[])==[50110,"24:6"])
	land.close.pressed.emit()
	assert(guild.request(land.events.pop_front(),role,[])==[50101,"9:24"])
	assert(not guild.opened and not guild.territories)
	view.free()
