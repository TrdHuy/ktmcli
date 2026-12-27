# Tổ đội, người chơi quanh đó, bạn bè, thư và lịch hoạt động.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_team,
		check_contacts,
		check_mail,
		check_attachments,
		check_people,
		check_nearby,
		check_agenda]

func check_team():
	preload("res://tests/role_previews.gd").run(root,preload("res://src/ui/view.gd").new(),preload("res://src/game/wardrobe.gd").new())
	preload("res://tests/social_wire.gd").run(root,AidTransport,preload("res://src/ui/team.gd"),preload("res://src/ui/guild.gd"))
	preload("res://tests/team_frame.gd").run(root,preload("res://src/ui/team.gd"),preload("res://src/infra/network/team.gd"),preload("res://src/infra/network/proto.gd"),preload("res://src/game/team_cards.gd"))
	preload("res://tests/team_applicants.gd").run(root,preload("res://src/ui/team.gd"),preload("res://src/infra/network/team.gd"),preload("res://src/infra/network/proto.gd"))
	const Model = preload("res://src/infra/network/proto.gd")
	var team = preload("res://src/infra/network/team.gd").new()
	var ui = preload("res://src/ui/team.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.me = 9
	team.ingest(50016,"4:75:Leader".to_utf8_buffer(),9)
	ui.receive(team.snapshot())
	assert(ui.dialog.visible)
	ui.choose("accept",-1)
	assert(ui.events.pop_front().other==75)
	assert(team.request("accept",75,4)==[50018,"-1|4"])
	assert(team.request("decline",75,4)==[50019,"75|-1|0"])
	assert(team.request("approve",32,4)==[50018,"32|4"])
	assert(team.request("reject",32,4)==[50019,"-1|32|1"])
	var leader := {2:75,3:"Leader",7:18,11:33,12:45}
	var player := {2:9,3:"Sample",7:12,11:35,12:85}
	team.ingest(50018,Model.encode("team_info",{1:4,2:75,3:[leader,player]}),9)
	ui.receive(team.snapshot())
	ui.open()
	assert(not ui.dialog.visible and ui.roster.get_child_count()==6 and ui.display_order==[75,9])
	team.ingest(50022,"9:Sample".to_utf8_buffer(),9)
	ui.receive(team.snapshot())
	ui.choose("select",75)
	assert(ui.controls.kick.visible and ui.controls.promote.visible)
	ui.choose("select",9)
	assert(not ui.controls.kick.visible and not ui.controls.promote.visible)
	var attrs := Model.encode("team_member_attributes",{1:75,2:5,3:80,4:70,5:28,6:88,7:3,8:2})
	team.ingest(50023,PackedByteArray([10,attrs.size()])+attrs,9)
	assert(team.members[75].hp==28 and team.members[75].map==5)
	team.ingest(50027,Model.encode("role_data_mini",{2:32,3:"Peer"}),9)
	assert(team.applicants.has(32))
	team.ingest(50024,Model.encode("team_member_changed",{1:32,7:1,8:"Peer"}),9)
	assert(team.members.has(32) and not team.applicants.has(32))
	team.ingest(50021,Model.encode("team_member_changed",{1:32,7:0,8:"Peer"}),9)
	assert(not team.members.has(32))
	team.ingest(50025,PackedByteArray(),9)
	assert(team.id==-1 and team.members.is_empty())
	team.ingest(50017,"52".to_utf8_buffer(),9)
	assert(team.id==52 and team.leader==9)
	preload("res://tests/mini_team.gd").check(ui,team,Model)
	ui.free()
	print("PASS team protocol, invitation, membership, role swap and leave")

func check_people():
	preload("res://tests/other_roles_events.gd").run(root,AidTransport,preload("res://tests/social_wire.gd"),preload("res://src/infra/network/session.gd"),preload("res://src/ui/people.gd"))
	preload("res://tests/contact_details.gd").run(root,preload("res://src/ui/friends.gd"),preload("res://src/infra/network/friends.gd"),preload("res://src/infra/network/proto.gd"))
	preload("res://tests/player_ranking.gd").run(root,preload("res://src/ui/people.gd"),preload("res://src/infra/network/proto.gd"))
	const Model = preload("res://src/infra/network/proto.gd")
	var ui = preload("res://src/ui/people.gd").new()
	var driver = preload("res://src/infra/network/driver.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	ui.me = 9
	driver.active = true
	for states in [{1:1,2:2},{1:4}]:
		driver.ingest(packed_frame(616,Model.encode("activity_icon_state_data",{1:states})))
	assert(driver.icon_states=={1:4,2:2})
	driver.ingest(packed_frame(616,PackedByteArray([10,100])))
	assert(driver.icon_states=={1:4,2:2})
	driver.character = {1:9}
	driver.ingest(server_frame(50055,"74:5")+server_frame(50055,"74:x"))
	assert(driver.people==[[50055,74,5]])
	var award := Model.encode("bonus_download",{1:true,2:[{1:99,2:2}]})
	driver.ingest(packed_frame(50071,award)+packed_frame(50071,PackedByteArray([18,99])))
	assert(driver.bonus_updates.size()==2 and driver.bonus_updates[0][2][0][1]==99)
	assert(driver.bonus_updates[1]==null)
	driver.drop()
	assert(driver.icon_states.is_empty() and driver.bonus_updates.is_empty())
	ui.choose("rank",{})
	assert(ui.events.pop_front()=={"op":"people","action":"rank","page":1,"type":0})
	var entry := {2:74,3:"Peer",6:25,7:135,8:0}
	driver.people_reply(50076,Model.encode("ranking",{1:[entry,{8:-1000}],2:0,3:11}))
	ui.receive(50076,driver.people.pop_front()[1])
	assert(ui.pages==2 and ui.page==1 and ui.results.get_child_count()==1)
	# Server đánh hạng từ 0: người đầu bảng hiện hạng 1, thẻ Cấp độ sáng ngay khi mở.
	assert(ui.results.get_child(0).fields[0].text=="1" and ui.own.text.ends_with("Không xếp hạng"))
	assert(ui.ranks.buttons[0].button_pressed and not ui.ranks.buttons[1].button_pressed)
	ui.receive(50076,{1:[entry,entry],2:0,3:11})
	assert(ui.own.text=="Thứ hạng bản thân: 1/11")
	ui.turn(1)
	ui.turn(1)
	assert(ui.page==2 and ui.events.size()==1)
	ui.events.clear()
	ui.choose("search",{})
	ui.choose("find",{})
	assert(not ui.footer.text.is_empty() and ui.events.is_empty())
	var player := {2:74,3:"Peer",7:25,8:117,9:240,22:-1,24:5}
	var raw := Model.encode("role_data_mini",player)
	driver.people_reply(50065,PackedByteArray([10,raw.size()])+raw)
	var row:Dictionary = driver.people.pop_front()[1]
	row[1].append({2:9})
	ui.receive(50065,row)
	assert(ui.results.get_child_count()==2)
	ui.details(row[1][0])
	assert(ui.commands.get_child(1).get_child_count()==2)
	ui.choose("ask",player)
	assert(driver.friends.request(ui.events.pop_front(),9)==[146,"74"])
	ui.choose("trade",player)
	var peer:int = ui.events.pop_front().role
	assert(not driver.trade.invite(peer,9,{},driver.tips))
	assert(driver.tips.pop_back().contains("xung quanh"))
	assert(driver.trade.invite(peer,9,{74:{}},[])==[172,"9:74:1:-1"])
	ui.team_id = 4
	ui.details(row[1][0])
	assert(ui.commands.get_child(1).get_child_count()==3)
	ui.names = {"5":{"Name":"Map"}}
	ui.receive(50066,player)
	assert(ui.report.link.get_parsed_text()=="Map (117, 240)")
	preload("res://tests/browse_rows.gd").check(ui,driver,Model)
	preload("res://tests/browse_actions.gd").check(ui,driver,Model)
	var card = preload("res://src/ui/inspection.gd").new()
	root.add_child(card)
	preload("res://tests/inspection.gd").check(card,preload("res://src/game/inspection.gd"),Model,preload("res://src/game/stage/equipment_glow.gd"))
	card.free()
	var npc := Model.encode("npctask_state",{1:42,2:1})
	driver.update_npc_states(154,PackedByteArray([10,npc.size()])+npc)
	for packet in ["41:2","42:x","42:3:1"]:
		driver.update_npc_states(153,packet.to_utf8_buffer())
	assert(driver.character[29]==[{1:42,2:1}])
	driver.update_npc_states(153,"42:2".to_utf8_buffer())
	assert(driver.character[29]==[{1:42,2:2}])
	ui.free()
	driver.free()
	print("PASS player search, ranking pagination, invite availability and map position")

func check_contacts():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var book = driver.friends
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	var menu = preload("res://src/ui/friends.gd").new()
	root.add_child(menu)
	var data := Proto.encode("friend_data",{1:6,2:12,3:"Guest",4:10,6:1})
	var wire := PackedByteArray([10,data.size()])
	wire.append_array(data)
	driver.ingest(packed_frame(142,wire))
	menu.receive(book.snapshot(),{})
	assert(menu.panel.visible and menu.lines.get_child_count()==1)
	menu.show()
	menu.layout(Vector2(1280,720))
	var popup = menu.popup
	popup.open(Vector2(100,100),menu.panel.size,{1:6,2:12})
	popup.outside.opened = -1
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = popup.global_position+Vector2(20,20)
	popup._input(touch)
	assert(popup.outside.delay<0)
	popup._process(0.2)
	assert(popup.visible and popup.current[2]==12)
	touch.position = Vector2.ZERO
	popup._input(touch)
	popup._process(0.05)
	assert(popup.visible and popup.events.is_empty())
	popup._process(0.06)
	assert(not popup.visible and popup.events.is_empty())
	popup.open(Vector2(100,100),menu.panel.size,{1:6,2:12})
	popup.remove.pressed.emit()
	assert(book.request(popup.events.pop_front(),9)==[144,"6:9"] and not popup.visible)
	popup.open(Vector2(100,100),menu.panel.size,{1:6,2:12})
	popup.info.pressed.emit()
	assert(popup.events.pop_front().role==12 and not popup.visible)
	assert(book.request({"action":"list"},9)==[142,"9"])
	for i in 2:
		driver.ingest(packed_frame(146,Proto.encode("role_data_mini",{2:22,3:"Alpha",7:48})))
	assert(book.requests.size()==1)
	menu.receive(book.snapshot(),{})
	menu.select(3)
	menu.pending.accept.pressed.emit()
	assert(book.request(menu.events.pop_back(),9)==[143,"-1:22:Alpha:0"])
	assert(book.request({"action":"reject","role":22},9)==[145,"22"])
	driver.ingest(packed_frame(145,"9:22".to_utf8_buffer()))
	assert(book.requests.is_empty())
	for kind in [0,1,2]:
		driver.ingest(packed_frame(143,Proto.encode("friend_data",{1:6,2:12,3:"Guest",10:kind})))
		assert(book.contacts.size()==1 and book.contacts[6][10]==kind)
	assert(book.receive(143,Proto.encode("friend_data",{1:-10001,10:1}),9).contains("Chặn"))
	assert(book.request({"action":"remove","db":6},9)==[144,"6:9"])
	driver.ingest(packed_frame(144,"6:Guest:9".to_utf8_buffer()))
	assert(not book.contacts)
	assert(menu.page_rows(range(6),1)==range(5))
	assert(menu.page_rows(range(7),2).is_empty())
	assert(menu.page_rows(range(17),2)==range(6,17))
	menu.free()
	driver.free()
	print("PASS contact types, invitations, removal and reference page ranges")

func check_nearby():
	preload("res://tests/other_face.gd").run(root,preload("res://src/ui/nearby.gd"),preload("res://src/infra/network/driver.gd"),preload("res://src/infra/network/proto.gd"))
	preload("res://tests/nearby.gd").run(root,preload("res://src/ui/nearby.gd"),preload("res://src/game/relations.gd"))
	var bonds = preload("res://src/game/relations.gd").new()
	assert(bonds.classify({10:3},{10:3},false,true,false)=="")
	assert(bonds.classify({6:3},{6:3},true,true,true)=="enemy")
	assert(bonds.classify({6:3,10:3},{6:3},true,false,false)=="")
	assert(bonds.classify({8:4},{8:4,10:3},true,false,false)=="")
	assert(bonds.classify({10:5,51:1},{10:5,51:2},true,false,true)=="danger")
	assert(bonds.classify({10:5,51:-1},{10:5,51:2},true,false,false)=="")
	assert(bonds.classify({10:6,37:1},{37:2},true,false,false)=="enemy")
	assert(bonds.classify({10:1},{10:2},true,false,false)=="danger")
	assert(bonds.classify({10:4},{11:2},true,false,false)=="enemy")
	var data := {"nearby":{},"members":{},"relation":{},"duel_id":-1,"hostile":{}}
	var players := {}
	for i in range(1,13):
		data.nearby[i] = {1:i,2:"Guest %d"%i,4:5,5:16,10:3,13:14-i,14:0,16:10,17:20}
		players[i] = {"point":Vector2(14-i,0)}
	data.relation[10] = 0
	for id in players:
		players[id].hp = 10
	assert(not bonds.candidate(data,players,Vector2.ZERO,true,false,false))
	data.duel_id = 4
	assert(bonds.candidate(data,players,Vector2.ZERO,true,false,false).id==4)
	assert(not bonds.candidate(data,players,Vector2.ZERO,false,false,false))
	data.duel_id = -1
	data.relation[10] = 3
	bonds.target = 1
	assert(bonds.candidate(data,players,Vector2.ZERO,true,true,false).id==1)
	assert(bonds.candidate(data,players,Vector2.ZERO,true,false,false).id==12)
	players[1].hp = 0
	assert(bonds.candidate(data,players,Vector2.ZERO,false,false,true).id==1)
	players[1].hp = 10
	var state:Dictionary = bonds.refresh(data,Vector2.ZERO,players,true,{"5":{"Name":"School"}},true)
	assert(state.near.size()==10 and state.enemies.size()==4)
	assert(state.enemies[0].id==12 and state.enemies[3].id==9)
	var panel = preload("res://src/ui/nearby.gd").new()
	root.add_child(panel)
	panel.show()
	panel.display(state)
	assert(panel.rows.get_child_count()==10 and panel.cells[0].school.text=="School")
	panel.enemies.get_child(0).pressed.emit()
	assert(panel.events.pop_front()=={"op":"select_peer","role":12,"enemy":true})
	panel.target.display(1,data.nearby,{},{"5":{"Name":"School"}},{},{},{},true,true)
	assert(panel.target.health.text=="10/20")
	panel.target.avatar.button_down.emit()
	panel.target.avatar.pressed.emit()
	assert(panel.events.pop_front()=={"op":"people","action":"browse","role":1})
	data.nearby.erase(1)
	state = bonds.refresh(data,Vector2.ZERO,players,true,{},false)
	assert(state.near.size()==10 and not state.enemies and 1 not in bonds.slots)
	panel.reset()
	assert(not panel.target.visible)
	panel.free()

func check_mail():
	const Proto = preload("res://src/infra/network/proto.gd")
	var box = preload("res://src/infra/network/mail.gd").new()
	var panel = preload("res://src/ui/mail.gd").new()
	root.add_child(panel)
	var packet := PackedByteArray()
	Proto.append_value(packet,1,"mail_data",{1:7,10:1,11:"Test",13:2,14:3})
	box.receive(365,packet)
	panel.receive(box.snapshot())
	assert(panel.panel.visible and panel.rows.item_count==1 and panel.claim.disabled)
	assert(box.request({"action":"read","id":7},9)==[366,"9:7"])
	box.receive(366,Proto.encode("mail_data",{1:7,12:"Coins"}))
	panel.receive(box.snapshot())
	assert(not panel.claim.disabled and panel.message.text.contains("Coins"))
	box.receive(366,Proto.encode("mail_data",{1:7,12:"Body",15:[{2:37,9:2}]}))
	panel.receive(box.snapshot())
	assert(not panel.claim.disabled and panel.message.text.contains("Body") and box.letters[7][8]==1)
	assert(box.receive(367,"-125:9:7".to_utf8_buffer()).contains("đầy"))
	assert(box.receive(368,"9:7:-101".to_utf8_buffer()).contains("chưa nhận"))
	assert(box.snapshot().is_empty() and box.letters[7][13]==2)
	box.receive(367,"1:9:7".to_utf8_buffer())
	panel.receive(box.snapshot())
	assert(panel.claim.disabled and not panel.remove.disabled and not box.letters[7][15])
	assert(box.request({"action":"claim","id":7},9).is_empty())
	box.receive(368,"9:7:1".to_utf8_buffer())
	panel.receive(box.snapshot())
	assert(panel.rows.item_count==0 and panel.remove.disabled)
	preload("res://tests/mail_rows.gd").check(panel,box,Proto)
	box.clear()
	panel.free()

func check_attachments():
	preload("res://tests/mail_attachments.gd").run(root,preload("res://src/ui/mail.gd"),preload("res://src/game/field.gd"),preload("res://src/infra/network/mail.gd"),preload("res://src/infra/network/proto.gd"))
	var field = preload("res://src/game/field.gd").new()
	root.add_child(field)
	var panel = preload("res://src/ui/mail.gd").new()
	root.add_child(panel)
	var row := {1:7,3:"A",4:"12:00",8:1,10:1,11:"Subject",12:"Body",13:0,14:12003,15:[{2:37,9:2}]}
	var state := {"selected":7,"open":true,"letters":[row]}
	var data:Dictionary = field.letter(state)
	assert(data.money.contains("1 Vạn 2003"))
	panel.receive(data)
	assert(panel.slots.get_child(0).tooltip_text=="#37 × 2")
	data.attachments[0].merge({"name":"Food","icon":[0,0,0,16,16]},true)
	panel.textures["items0"] = ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
	panel.receive(data)
	assert(panel.slots.get_child(0).icon is AtlasTexture)
	assert(panel.slots.get_child(0).tooltip_text=="Food × 2")
	row[10] = 0
	panel.receive(field.letter(state))
	assert(panel.claim.disabled and not panel.attachments.visible and panel.slots.get_child_count()==0)
	panel.free()
	field.free()

func check_agenda():
	preload("res://tests/agenda.gd").run(root,preload("res://src/ui/agenda.gd"),preload("res://src/game/field.gd"),preload("res://src/game/calendar.gd"))
	var field = preload("res://src/game/field.gd").new()
	root.add_child(field)
	field.role_level = 19
	field.journal = {"schedule":{"5":{"ID":5,"DayOfWeek":[2,8],"LevelJoin":20,"MsgTips":"tip","NPCID":7,
		"MapCode":12,"ItemReward":[123],"ActivityName":"Activity","State":0,"Time":[]}}}
	field.items = {"123":{"Name":"Reward"}}
	field.journal = JSON.parse_string(JSON.stringify(field.journal))
	var ui = preload("res://src/ui/agenda.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	var monday:Dictionary = field.agenda(0,0)
	assert(monday.day==2 and monday.entries[0].rewards[0].name=="Reward")
	assert(field.agenda(0,6*86400000).day==8 and field.agenda(3,0).entries.is_empty())
	ui.show_day(monday)
	ui.rows[0].button.pressed.emit()
	var intent = ui.events.pop_front()
	assert(intent=={"op":"world_travel","activity":5,"npc":7,"destination":12})
	assert(field.activity_warning(intent.activity).contains("20") and ui.panel.visible)
	field.role_level = 20
	assert(field.activity_warning(intent.activity)=="tip")
	field.journal.schedule["5"].MsgTips = ""
	field.alive = true
	assert(field.activity_warning(intent.activity)=="")
	ui.free()
	field.free()
	print("PASS activities, week boundary, level, notice and NPC destination")
