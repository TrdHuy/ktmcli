extends SceneTree

const Codec = preload("res://src/infra/network/proto.gd")

class Sink extends "res://src/infra/network/driver.gd":
	var packets := []
	var fail := -1
	func request(command:int,_body:String) -> PackedByteArray:
		assert(command==106)
		return "9".to_utf8_buffer()
	func write_frame(packet:PackedByteArray) -> Error:
		var raw := packet.duplicate()
		preload("res://tests/social_wire.gd").mask_range(raw,0,raw.size(),Wire.MASK)
		var command := raw.decode_u16(4)
		packets.append([command,raw.slice(11)])
		return ERR_CONNECTION_ERROR if fail==command else OK
	func frame(command:int,body:PackedByteArray):
		var head := PackedByteArray()
		head.resize(6)
		head.encode_u32(0,body.size()+2)
		head.encode_u16(4,command)
		ingest(head+body)
	func forced(message:String):
		frame(162,message.to_utf8_buffer())

func _initialize():
	verify.call_deferred()

func check_gate_retry():
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.map_id = 6
	game.tables = {"maps":{"28":{"Level":0}}}
	game.stage.sprites.crowd.portals.reset(true,[[1,"gate",3030,4630,28,1,9110,1110,100]],game.tables.maps,0)
	var sink := Sink.new()
	sink.active = true
	sink.role_id = 9
	sink.map_id = 6
	sink.character = {1:9,12:6}
	# The server ignores a request on the circumference. A local proximity
	# check must never change the map before the server acknowledges it.
	game.hero = Vector2(3130,4630)
	assert(game.portal(2,1).is_empty())
	game.hero = Vector2(3053,4609)
	for attempt in 3:
		assert(game.portal(1.9,1).is_empty())
		var request:Dictionary = game.portal(0.11,1)
		assert(sink.portal(request))
		assert(sink.packets.size()==attempt+1 and sink.packets.back()[0]==123)
		var msg = Codec.decode("scmap_change",sink.packets.back()[1],[1,2,3,4,5])
		assert([msg[1],msg[2],msg[3],msg[4],msg[5]]==[9,1,28,9110,1110])
		assert(not sink.transfer and sink.map_id==6 and sink.active)
	sink.frame(123,Codec.encode("scmap_change",{1:9,2:1,3:28,4:9110,5:1110,7:-1}))
	assert(sink.map_id==28 and sink.transfer and sink.spawn==Vector2(9110,1110))
	assert(not sink.active and not sink.portal(game.portal(2,1)) and sink.packets.size()==3)
	game.free()
	sink.free()

func verify():
	const Identity = preload("res://src/infra/network/sign_in.gd")
	assert(Identity.device_fields("Android","SM-X236B")==["SM-X236B","SM-X236B"])
	assert(Identity.device_fields("iOS","iPhone10,5")==["iPhone10,5","iPhone8Plus"])
	assert(Identity.device_fields("iOS","iPhone10,2")==["iPhone10,2","iPhone8Plus"])
	assert(Identity.device_fields("Web","ignored")==["Unknow","-1"])
	assert(Identity.device_fields("Linux","ignored")==["Unknow","-1"])
	check_gate_return()
	check_gate_retry()
	var sink := Sink.new()
	sink.role_id = 9
	sink.map_id = 6
	sink.active = true
	sink.character = {1:9,12:6,13:21,14:38,15:7,16:0,17:99,18:2,19:70,20:3,21:20}
	for bad in ["9:5:54","9:8:?:22:0:1","7:9:54:29:1:1"]:
		sink.forced(bad)
	assert(not sink.packets and sink.character[16]==0)
	sink.forced("9:55:900:200:6:1")
	assert(sink.packets.size()==1,"Forced map change must acknowledge the GS notification")
	var req = Codec.decode("scmap_change",sink.packets[0][1],[1,2,3,4,5])
	assert(sink.packets[0][0]==123 and req[1]==9 and req[2]==-1 and req[3]==55 and req[4]==900 and req[5]==200)
	assert(req[6]==0 and req[8]==0)
	assert(sink.character[16]==99 and sink.character[18]==70 and sink.character[20]==20)
	assert(sink.map_id==6 and not sink.transfer)
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.motion.path = [Vector2(330,100)]
	game.posture.seated = true
	game.apply_motion(sink.steering)
	assert(not game.motion.path and not game.posture.seated)
	sink.forced("9:55:900:200:6:1")
	assert(sink.portal({"map":55,"key":2,"x":900,"y":200}))
	assert(sink.packets.size()==1)
	sink.frame(123,Codec.encode("scmap_change",{1:10,7:-1,3:36,4:3,5:7}))
	assert(sink.conversion.waiting and sink.map_id==6)
	sink.frame(123,Codec.encode("scmap_change",{1:9,2:23,3:14,7:5,8:1}))
	assert(sink.conversion.waiting and sink.rejection=={"id":1,"goal":14})
	sink.frame(123,Codec.encode("scmap_change",{1:9,7:2}))
	assert(sink.portal_error=="Cấp độ không đủ." and not sink.conversion.waiting)
	sink.character[16] = 45
	sink.forced("9:55:301:128:4:0")
	assert(sink.character[16]==45 and sink.packets.size()==2)
	sink.stalls.title = "T"
	sink.stalls.mine = {2:9}
	sink.stalls.other = {2:73}
	# Open exchange 85 with role 73: our request, then the partner's agreement.
	for line in ["85:9:73:1","85:9:73:3"]:
		sink.trade.receive(line,9,{73:{2:"B"}},[],[])
	sink.duel.opponent = 73
	sink.duel.hostile = {73:true}
	sink.duel.attackers = [73]
	sink.team.id = 45
	sink.team.members = {9:{"name":"A"},73:{"name":"B"}}
	sink.team.listing = {91:{"name":"C"}}
	sink.prompts = [{"duel":73},{"trade":{"role":73}},{1:1}]
	sink.frame(123,Codec.encode("scmap_change",{1:9,2:-1,3:55,4:310,5:140,6:7,7:-1}))
	assert(sink.transfer and not sink.active and not sink.rejection and not sink.portal_error)
	assert(sink.map_id==55 and sink.spawn==Vector2(310,140) and sink.character[15]==7)
	assert(sink.revival=={"close":true} and not sink.stalls.title and not sink.stalls.mine and not sink.stalls.other)
	assert(sink.duel.opponent==-1 and not sink.duel.hostile and not sink.duel.attackers)
	assert(sink.trade.ticket==-1 and sink.trade.partner==-1 and sink.prompts==[{1:1}])
	assert(sink.team.id==45 and sink.team.snapshot().members.has(73) and not sink.team.listing)
	sink.transfer = false
	sink.packets.clear()
	preload("res://tests/entry_ready.gd").prepare(sink.entry,sink.role_id,Codec)
	assert(await sink.begin_play())
	assert(sink.packets[0][0]==688 and sink.packets[1][0]==172 and sink.packets[2][0]==124)
	assert(sink.packets[1][1].get_string_from_utf8()=="9:73:4:85")
	sink.team.id = -1
	sink.frame(123,Codec.encode("scmap_change",{1:9,3:6,4:21,5:38,7:-1}))
	assert(not sink.team.members and not sink.conversion.take_cancel())
	sink.transfer = false
	sink.active = true
	sink.fail = 123
	sink.forced("9:55:301:128:4:0")
	assert(not sink.active and sink.resume_state.role==9 and not sink.conversion.waiting)
	sink.free()
	check_resume(game)
	check_rejoin(game)
	game.free()
	check_windows()
	print("PASS scene transfer notification, revive flags, stale replies, party and UI lifecycle")
	quit()

func check_windows():
	var view = preload("res://src/ui/view.gd").new()
	root.add_child(view)
	var playing := {"phase":"playing","role":9,"name":"A","enabled":true}
	view.show_session(playing)
	view.board.enter_map(304)
	assert(view.board.active and view.board.panel.visible)
	view.board.streak.announce(7)
	view.profile.panel.show()
	view.profile.allocation.show()
	view.hotkeys.show()
	view.hotkeys.chooser.show()
	view.hotkeys.selected = 2
	view.nearby.panel.show()
	view.trade.show()
	view.trade.state = {"ticket":85}
	view.trade.dialog.show()
	view.trade.events = [{"op":"trade"}]
	view.stalls.show()
	view.stalls.pending = {"id":91}
	view.stalls.events = [{"op":"stall"}]
	view.show_session({"phase":"loading_region","role":9,"enabled":true})
	assert(not view.profile.panel.visible and not view.profile.allocation.visible and not view.hotkeys.visible)
	assert(not view.hotkeys.chooser.visible and view.hotkeys.selected==-1)
	assert(not view.nearby.panel.visible and not view.board.streak.visible and not view.board.active)
	assert(not view.trade.visible and not view.trade.state and not view.trade.events and not view.trade.dialog.visible)
	assert(not view.stalls.visible and not view.stalls.pending and not view.stalls.events)
	view.board.enter_map(22)
	view.show_session(playing)
	assert(not view.board.active and not view.board.streak.visible)
	view.free()

func check_resume(game):
	var data := {"phase":"playing","local_id":9,"name":"A","spawn":Vector2(100,200)}
	game.map_id = 6
	game.tasks.start({"1":{"PrevTask":-1}},[{1:18,2:33}],[{1:0,2:1}])
	game.tracked = [{"id":88}]
	game.tracker_map = 6
	game.tracker_level = game.role_level
	game.combat.mode = 1
	game.combat.region = 6
	game.skill_buttons.mode = 1
	# Keep references to all routes across the scene boundary.
	var previous := [game.motion]
	for group in [game.players,game.creatures,game.fallen]:
		var route = preload("res://src/game/motion.gd").new()
		group[98] = {"motion":route}
		previous.append(route)
	for route in previous:
		route.path = [Vector2(12,15)]
		route.walking = true
		route.following = 72
	game.session({"phase":"loading_region"})
	for route in previous:
		assert(route.path.is_empty() and not route.walking and route.following==-1)
	assert(game.motion!=previous[0] and not game.motion.path)
	assert(not game.players and not game.creatures and not game.fallen)
	game.session(data)
	game.quest_updates([])
	assert(not game.skill_buttons.mode and not game.combat.mode)
	assert(game.tasks.completed.has(1) and game.tracked[0].id==33)
	var full := []
	for i in 100:
		full.append({1:i+1,3:-1})
	assert(game.merchant.start(0,{8:true},full,game.map_id,Vector2.ZERO))
	game.merchant.track(0,1)
	game.skill_buttons.mode = 1
	game.session({"phase":"loading_region"})
	game.session(data)
	assert(game.merchant.active and game.merchant.fight==1 and game.skill_buttons.mode==1)

# Rớt mạng rồi nối lại: tự đánh chạy tiếp đúng loại đang bật (KiemTheMobile#441).
func check_rejoin(game):
	const HOME := 6
	var hero := {"phase":"playing","local_id":9,"name":"A","spawn":Vector2(100,200),"vitals":{"values":[50,1,1,1]}}
	var back := ["disconnected","reconnecting","loading_region"]
	# mode đang bật, các bước tới khi vào lại, bản đồ và nhân vật lúc vào lại -> mode sau đó
	for row in [[7,back,HOME,{},7,"tự đánh"],[8,back,HOME,{},8,"PK"],[7,["reconnecting","loading_region"],HOME,{},7,"nối lại ngay trong khung bị ngắt"],
			[0,back,HOME,{},0,"trước đó không bật"],[7,back,8,{},0,"sang bản đồ khác"],[7,back,HOME,{"local_id":10},0,"nhân vật khác"],
			[7,back,HOME,{"vitals":{"values":[0,1,1,1]}},0,"đã chết"],[7,back,HOME,{"vitals":{}},0,"chưa có số máu"],[7,["disconnected","guest","roster","loading_region"],HOME,{},0,"đăng nhập lại từ đầu"],
			[7,["loading_region"],HOME,{},0,"chuyển bản đồ thường"]]:
		game.map_id = HOME
		game.session(hero)
		game.interrupt_activity()
		if row[0]:
			game.toggle_combat(row[0])
		for phase in row[1]:
			game.session({"phase":phase})
			assert(phase=="loading_region" or not game.skill_buttons.mode,"%s: chưa nối xong mà đã đánh"%row[5])
		game.map_id = row[2]
		game.session(hero.merged(row[3],true))
		assert(game.skill_buttons.mode==row[4],"%s: %d"%[row[5],game.skill_buttons.mode])
		# Chỉ một lần: về sau đổi bản đồ thì vẫn tắt như cũ.
		game.map_id = HOME
		game.session({"phase":"loading_region"})
		game.session(hero)
		assert(not game.skill_buttons.mode,row[5])
	# Đang đi bán đồ thì chuyến đi đã bỏ, không đánh giữa thành.
	game.toggle_combat(7)
	var full := range(100).map(func(i): return {1:i+1,3:-1})
	assert(game.merchant.start(1000000,{8:true},full,game.map_id,Vector2.ZERO))
	for phase in back:
		game.session({"phase":phase})
	game.session(hero)
	assert(not game.skill_buttons.mode and not game.merchant.active)

func check_gate_return():
	var gates = preload("res://src/game/stage/portals.gd").new()
	var single := [[1,"A",0,10,1]]
	gates.reset(true,single,null,0)
	var first:Dictionary = gates.units[0][7]
	gates.tick(320,PackedByteArray([1]),1)
	assert(first.depth==10 and first.tint.a==0.5 and first.phase>0)
	for i in 2:
		gates.reset(true,single,null,400+i)
		assert(not is_same(gates.units[0][7],first))
	gates.reset(false,[],null,500)
	gates.reset(false,[],null,600)
	assert(not gates.active and not gates.units)
	var batch := [[-1,"",0,0,1],[11,"",0,0,2]]
	for i in 11:
		batch.append([i,"B",10,20,1])
	gates.reset(true,batch,{"1":{}},700)
	assert(gates.active==batch.slice(2,12) and gates.units.size()==10)
	assert(is_same(gates.units[0][7],first))
	assert(first.depth==0 and first.tint==Color.WHITE and first.phase==-1)
	for i in 10:
		assert(gates.units[i][0]==i and gates.units[i][2]=="B")
		for j in i:
			assert(not is_same(gates.units[i][7],gates.units[j][7]))
	print("PASS portal allocation order, duplicate cleanup, tint and depth after transfer")
