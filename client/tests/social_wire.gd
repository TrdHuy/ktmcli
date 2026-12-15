extends RefCounted

# Decode requests captured in memory, without a backend.
static func sent(driver) -> Array:
	var packet:PackedByteArray = driver.frames.pop_front()
	driver.Wire.mask_range(packet,0,packet.size(),driver.Wire.MASK)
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
	assert(ui.dialog.visible and ui.question.text.contains("[Peer]"))
	driver.send_team("decline",12)
	assert(sent(driver)==[50019,"12|-1|0"])
	driver.preferences.data = {1:{15:true}}
	driver.ingest(frame(50016,"4:12:Peer"))
	ui.receive(driver.team.snapshot())
	assert(not ui.dialog.visible and sent(driver)==[50018,"-1|4"])
	var roster := {1:8,2:12,3:[{2:9,3:"Me"},{2:12,3:"Peer"}]}
	driver.ingest(frame(50020,driver.Proto.encode("team_info",roster)))
	ui.receive(driver.team.snapshot())
	assert(ui.panel.visible and ui.state.members.has(12))
	assert(ui.state.id==4 and ui.state.leader==9)
	driver.ingest(frame(50026,"17:5:19")+frame(50026,"9:5:19")+frame(50026,"20:5:19"))
	driver.ingest(frame(50026,"17:0:bad"))
	assert(driver.peers[17]=={34:5,35:19} and not driver.peers.has(20))
	assert(driver.character[34]==4 and driver.character[35]==9 and not driver.team.snapshot())
	driver.ingest(frame(50022,"12:Peer")+frame(50027,driver.Proto.encode("role_data_mini",{2:20,3:"Guest"})))
	assert(driver.peers[12][35]==12 and driver.peers[17][35]==19)
	assert(driver.character[35]==12 and driver.tips.size()==2)
	assert(driver.tips.pop_front().contains("Peer") and driver.tips.pop_front().contains("Guest"))
	assert(driver.team.snapshot().tip.is_empty())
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
	ui.submit()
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
