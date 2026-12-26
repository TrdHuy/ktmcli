extends RefCounted

# Captured frames are still masked for the server.
static func mask_range(data:PackedByteArray,start:int,count:int,key:int):
	for index in range(start,start+count):
		data[index] ^= key

# Decode requests captured in memory, without a backend.
static func sent(driver) -> Array:
	var packet:PackedByteArray = driver.frames.pop_front()
	mask_range(packet,0,packet.size(),driver.Wire.MASK)
	return [packet.decode_u16(4),packet.slice(11).get_string_from_utf8()]

static func frame(code:int,body) -> PackedByteArray:
	var bytes:PackedByteArray = body.to_utf8_buffer() if body is String else body
	var header := PackedByteArray()
	header.resize(6)
	header.encode_u32(0,2+bytes.size())
	header.encode_u16(4,code)
	return header+bytes

static func run(root,transport,team_view,guild_view):
	var driver = transport.new()
	group_names(driver.family,driver.guild)
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,6:24,7:300,8:11,34:4,35:9,38:2,39:1}
	driver.team.id = 4
	driver.team.leader = 9
	driver.peers = {12:{34:4,35:9},17:{34:-1,35:-1}}
	team(driver,root,team_view)
	family(driver)
	guild(driver,root,guild_view)
	driver.free()

static func team(driver,root,team_view):
	var ui = team_view.new()
	root.add_child(ui)
	ui.me = 9
	driver.ingest(frame(50016,"4:12:Peer"))
	ui.receive(driver.team.snapshot())
	assert(ui.dialog.visible and ui.dialog.rich.get_parsed_text().contains("[Peer]"))
	ui.dialog.cancel.pressed.emit()
	var response:Dictionary = ui.events.pop_front()
	driver.send_team(response.action,response.other,response.invitation)
	assert(sent(driver)==[50019,"12|-1|0"])
	driver.ingest(frame(50016,"5:17:River")+frame(50016,"6:12:Peer"))
	ui.receive(driver.team.snapshot())
	assert(ui.dialog.title.text=="Mời vào đội" and "[Peer]" in ui.dialog.rich.get_parsed_text())
	ui.dialog.accept.pressed.emit()
	response = ui.events.pop_front()
	# Another team can arrive from the very same player before dispatch.
	driver.ingest(frame(50016,"7:12:Peer"))
	driver.send_team(response.action,response.other,response.invitation)
	assert(sent(driver)==[50018,"-1|6"])
	driver.send_team(response.action,response.other,response.invitation)
	assert(not driver.frames)
	ui.receive(driver.team.snapshot())
	assert(ui.state.invite.team==7)
	ui.dialog.cancel.pressed.emit()
	response = ui.events.pop_front()
	driver.send_team(response.action,response.other,response.invitation)
	assert(sent(driver)==[50019,"12|-1|0"])
	ui.receive(driver.team.snapshot())
	assert("[River]" in ui.dialog.rich.get_parsed_text())
	driver.preferences.data = {1:{15:true}}
	driver.ingest(frame(50016,"bad"))
	assert(not driver.frames)
	ui.dialog.accept.pressed.emit()
	response = ui.events.pop_front()
	driver.send_team(response.action,response.other,response.invitation)
	assert(sent(driver)==[50018,"-1|5"])
	print("PASS stacked invitations, stable team on reply, duplicate and malformed dispatch")
	driver.ingest(frame(50016,"4:12:Peer"))
	ui.receive(driver.team.snapshot())
	assert(not ui.dialog.visible and sent(driver)==[50018,"-1|4"])
	var live := {1:4,2:9,3:[{2:9,3:"Me"},{2:12,3:"Peer"}]}
	driver.ingest(frame(50018,driver.Proto.encode("team_info",live)))
	ui.receive(driver.team.snapshot())
	assert(driver.tips.pop_front().contains("gia nhập"))
	var roster := {1:8,2:12,3:[{2:9,3:"Me"},{2:12,3:"Test"},{2:19,3:"Other"}]}
	driver.ingest(frame(50020,driver.Proto.encode("team_info",roster)))
	ui.receive(driver.team.snapshot())
	assert(ui.panel.visible and ui.state.members.has(12))
	assert(ui.state.id==4 and ui.state.leader==9)
	assert(ui.state.members[12].name=="Test" and ui.mini.rows[12].data.name=="Peer")
	assert(not driver.team.members.has(19) and not ui.mini.rows.has(19))
	driver.ingest(frame(50020,driver.Proto.encode("team_info",live)))
	assert(not driver.team.snapshot() and driver.team.roster().has(19))
	var stats = driver.Proto.encode("team_member_attributes",{1:12,2:5,5:27,6:32})
	driver.ingest(frame(50023,PackedByteArray([10,stats.size()])+stats))
	ui.receive(driver.team.snapshot())
	assert(ui.state.members[12].hp==27 and ui.mini.rows[12].data.hp==27)
	driver.ingest(frame(50026,"17:5:19")+frame(50026,"9:5:19")+frame(50026,"20:5:19"))
	driver.ingest(frame(50026,"17:0:bad"))
	assert(driver.peers[17]=={34:5,35:19} and not driver.peers.has(20))
	assert(driver.character[34]==4 and driver.character[35]==9 and not driver.team.snapshot())
	driver.ingest(frame(50022,"12:Peer")+frame(50027,driver.Proto.encode("role_data_mini",{2:20,3:"Guest"})))
	assert(driver.peers[12][35]==12 and driver.peers[17][35]==19)
	assert(driver.character[35]==12 and driver.tips.size()==2)
	assert(driver.tips.pop_front().contains("Peer") and driver.tips.pop_front().contains("Guest"))
	assert(driver.team.snapshot().tip.is_empty())
	ui.choose("close",-1)
	var action = ui.events.pop_front()
	driver.send_team(action.action,action.other)
	assert(not driver.frames and not driver.team.roster().has(19))
	driver.ingest(frame(50020,driver.Proto.encode("team_info",live)))
	ui.receive(driver.team.snapshot())
	assert(ui.panel.visible and ui.state.members.size()==2)
	driver.ingest(frame(50027,driver.Proto.encode("role_data_mini",{2:9,3:"Me"})))
	driver.ingest(frame(50025,""))
	ui.receive(driver.team.snapshot())
	assert(ui.state.requests.keys()==[20] and not ui.state.members and not ui.mini.rows)
	driver.ingest(frame(50017,"0"))
	ui.receive(driver.team.snapshot())
	assert(ui.state.members.has(9) and ui.mini.rows.has(9))
	driver.ingest(frame(50017,"32"))
	assert(not driver.team.applicants)
	driver.tips.clear()
	ui.free()
	print("PASS team invitations, roster, nearby team and leadership, batched notifications")

static func family(driver):
	driver.ingest(frame(50044,driver.Proto.encode("g2_c_open_ui",{1:"UIFamilyList"})))
	assert(sent(driver)==[50085,"9"])
	assert(driver.family.destroy_packet(9,11)==[50086,"9:11"])
	driver.ingest(frame(50044,driver.Proto.encode("g2_c_open_ui",{1:"UICreateFamily"})))
	assert(driver.family.snapshot().mode=="create")
	driver.ingest(frame(50082,"1"))
	assert(driver.family.snapshot().mode=="close")
	driver.ingest(frame(50085,PackedByteArray([0]))+frame(50092,PackedByteArray([0])))
	assert(driver.tips.pop_front()=="Truy vấn danh sách gia tộc thất bại, hãy thử lại!")
	assert(driver.tips.pop_front()=="Truy vấn thông tin gia tộc thất bại, hãy thử lại!")
	assert(not driver.family.snapshot() and not driver.frames)
	print("PASS family list, creation, invalid responses and dormant dissolution encoding")

static func guild(driver,root,guild_view):
	var ui = guild_view.new()
	root.add_child(ui)
	driver.ingest(frame(50101,driver.Proto.encode("guild_infomation",{1:24,2:"River",7:900,8:65,10:15,12:"Test"})))
	ui.receive(driver.guild.snapshot().merged({7:"900",9:"0",10:"15","silver":300,"family_rank":1}))
	assert(ui.panel.visible and ui.tools.get_child(4).visible)
	ui.edit("quit")
	ui.numbers.dialog.accept.pressed.emit()
	var request = ui.events.pop_front()
	assert(not ui.panel.visible and request.confirmed)
	driver.send_guild(request)
	assert(sent(driver)==[50121,"24"])
	driver.character[39] = 2
	driver.send_guild(request)
	assert(not driver.frames)
	var labels := {50105:"thành viên ưu tú",50106:"quan hàm",50115:"cổ tức bang hội"}
	for command in labels:
		driver.ingest(frame(command,PackedByteArray([0])))
		assert(driver.tips.pop_front()=="Có lỗi khi truy vấn danh sách %s, hãy thử lại!"%labels[command])
	assert(not driver.guild.snapshot())
	ui.free()
	print("PASS family master leaves guild through 50121, rank guard, board errors")

static func notifications(root,transport,box_type,board_type):
	var driver = transport.new()
	driver.active = true
	var box = box_type.new()
	root.add_child(box)
	driver.ingest(frame(50002,"Đã nhận quà"))
	assert(driver.tips.pop_front()=="Đã nhận quà")
	for args in [[0,["1"],false,"Cancel:-1"],[1,[],true,"OK:0"],
			[1,["3","bad","5"],true,"OK:3"],[2,[],true,"OK:A B ???"]]:
		var prompt = driver.Proto.encode("g2_c_show_message_box",{1:37,2:args[0],4:"Body",5:args[1]})
		driver.ingest(frame(50060,prompt))
		box.present(driver.prompts.pop_front())
		assert(box.visible)
		if args[0]==2:
			box.edit.text = "  <i></i>  "
			box.reply(true)
			assert(box.visible and box.warning=="Hãy nhập giá trị!" and box.content.text=="Body")
			box.edit.text = " <i>A</i>   B   ắ🍵 "
		box.reply(args[2])
		assert(driver.message_reply(box.events.pop_front()))
		assert(sent(driver)==[50060,"37:%d:%s"%[args[0],args[3]]])
	box.free()
	var board = board_type.new()
	root.add_child(board)
	board.layout(Vector2(1280,720))
	for entry in [[50063,{1:20,2:1}],[50061,{1:"Test",2:"Text",3:["Line"]}],[50062,{1:5}],[50063,{1:20,2:0}]]:
		var code:int = entry[0]
		driver.ingest(frame(code,driver.Proto.encode(driver.BOARDS[code],entry[1])))
		var event = driver.boards.pop_front()
		board.accept(event[0],event[1])
		match code:
			50063: assert(board.active==(entry[1][2]==1))
			50061: assert(board.heading.text=="Test" and board.detail=="Text" and board.lines[0].text.text=="Line")
			50062: assert(board.streak.visible and board.streak.text.ends_with("5"))
	board.free()
	driver.free()
	print("PASS UTF-8 tips, 50060 typed input, ASCII replies, event, state and streak packets")

static func group_names(family,guild):
	var tips := []
	# The original word check looks for one matching UTF-16 code unit.
	for title in ["𐐀","🧩","💡!","𝟙","!?"]:
		var intent := {"action":"create","title":title}
		assert(not family.request(intent,9,0,tips))
		assert(not guild.request(intent,{6:0},tips))
		assert(tips.size()==2 and not guild.pending)
		tips.clear()
	for pair in [["𐐀A","??A"],["ớ","?"],["\u0301","?"],["\u203f","?"],["8!","8!"]]:
		var intent := {"action":"create","title":pair[0]}
		assert(family.request(intent,9,0,tips)==[50082,"9:"+pair[0]])
		assert(guild.request(intent,{6:0},tips)==[50100,pair[1]])
		assert(not tips)
		assert(guild.snapshot()=={"close":true})
