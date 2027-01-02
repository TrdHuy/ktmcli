extends "test_infra_module.gd"

# Điều khiển bot từ trang xem (KiemTheMobile#295), đi qua cửa infra và WebSocket thật trên loopback.
# Trang chứa game và dashboard là bản giả theo ktmbot src/viewer/AGENTS.md. Kiểm từng byte client gửi:
# chỉ xem thì đúng một HELLO, được giao thì gửi PACKET, trả hoặc mất quyền thì thôi ngay.
const Grip = Data.Watch.Grip
const Out = SpectatorLink.Out
const HOST_TICKET := "ve-dieu-khien-1"
const NPC := 77

class Page:
	var state := "idle"
	var ticket = ""
	var watchTicket = ""
	var error = ""
	var asked := 0

	func request():
		asked += 1
		state = "pending"

	func grant(value:String,next:=""):
		state = "ready"
		ticket = value
		watchTicket = next

# Nhận được nhiều kết nối nối tiếp nhau, giữ từng message client gửi.
class Hub extends Dashboard:
	var sent := []
	var greeted := 0

	func poll():
		if accepted:
			peer.poll()
			while peer.get_available_packet_count():
				sent.append(peer.get_packet())
			if peer.get_ready_state()==WebSocketPeer.STATE_CLOSED:
				fresh()
		if not accepted and listener.is_connection_available():
			assert(peer.accept_stream(listener.take_connection())==OK)
			accepted = true
			greeted += 1

	func fresh():
		accepted = false
		peer = WebSocketPeer.new()
		peer.supported_protocols = PackedStringArray(["ktm-watch"])

	# [loại, nội dung] của mọi message từ lần hỏi trước. Mỗi message đúng một bản ghi.
	func take() -> Array:
		var rows := sent.map(func(raw):
			assert(raw.decode_u32(1)==raw.size()-5)
			return [raw[0],raw.slice(5)])
		sent = []
		return rows

var infra
var tap
var link
var driver
var hub:Hub
var page:Page
var view:Data.Frame

func state(name:String,mine:bool,extra:={}) -> PackedByteArray:
	return control({"event":"state","state":name,"mine":mine,"linked":true,"by":"100.64.0.5","code":"","text":"","map":6,"x":7810,"y":3390,
		"yield_ms":15000,"link_grace_ms":30000,"idle_ms":300000,"la":1}.merged(extra,true))

func control(data:Dictionary) -> PackedByteArray:
	return record(4,JSON.stringify(data).to_utf8_buffer())

func give(bytes:PackedByteArray):
	assert(hub.peer.put_packet(bytes)==OK)
	await turn(6)

func turn(count:=1):
	for i in count:
		await process_frame
		hub.poll()
		view = link.poll()

func until(done:Callable) -> bool:
	for i in 900:
		await turn()
		if done.call():
			return true
	return false

func act(op:String,data:={}):
	link.send(command(op,data))

# Command của các PACKET vừa gửi. 112 và 613 chạy theo nhịp nên bỏ ra.
func packets(rows:Array) -> Array:
	return rows.filter(func(r): return r[0]==Out.PACKET).map(func(r): return r[1].decode_u16(0)).filter(func(c): return c not in [112,613])

func body(rows:Array,command:int) -> PackedByteArray:
	for row in rows:
		if row[0]==Out.PACKET and row[1].decode_u16(0)==command:
			return row[1].slice(2)
	return PackedByteArray()

func role_with_skills() -> PackedByteArray:
	var role:Dictionary = Proto.decode("role_data",role_data(),[1])
	role[28] = [{1:71,2:1,3:3},{1:1,2:2,3:0}]
	return Proto.encode("role_data",role)

func snapshot_records() -> PackedByteArray:
	return record(0,frame(104,role_with_skills()))+record(2,PackedByteArray())

func open_page(offered:=true) -> bool:
	hub = Hub.new()
	page = Page.new()
	tap = Tap.new()
	if offered:
		tap.control_page.page = page
	infra = open(tap)
	tap.maps = {"6":{"Name":"sáu"},"35":{"Name":"ba lăm"}}
	link = infra.connection()
	link.watch("ws://127.0.0.1:%d/watch/qa-bot"%hub.start(),TICKET)
	driver = tap.gateway.link.driver
	assert(await until(func(): return hub.open()))
	await give(snapshot_records())
	assert(await until(func(): return view.phase=="playing"))
	return true

func close_page():
	infra.queue_free()
	hub.listener.stop()

func take_over():
	act("control_take")
	page.grant(HOST_TICKET)
	await turn(3)
	await give(state("human",true))
	assert(view.watch.grip==Grip.MINE)
	hub.take()

func check_viewing() -> bool:
	await open_page()
	assert(hub.take()==[[Out.HELLO,PackedByteArray()]])
	assert(view.watch.grip==Grip.NONE)
	await give(state("bot",false))
	assert(view.watch.grip==Grip.BOT and view.watch.active and view.watch.note=="")
	for op in Module.Command.PLAY:
		act(op,{"origin":Vector2(1,1),"target":Vector2(2,2),"path":"","skill":1,"direction":0,"point":Vector2.ZERO})
	driver.move({"origin":Vector2(1,1),"target":Vector2(2,2),"path":""})
	driver.send_text(50046,"")
	await turn(5)
	assert(hub.take().is_empty())
	await give(state("human",false))
	assert(view.watch.grip==Grip.OTHER)
	close_page()
	# Trang cũ không có window.watchControl: không một byte nào, không nút.
	await open_page(false)
	await give(state("bot",false))
	act("control_take")
	await turn(5)
	assert(view.watch.grip==Grip.NONE and hub.take().is_empty())
	close_page()
	print("PASS control: viewing sends HELLO only, an old page sends nothing")
	return true

func check_take_and_return() -> bool:
	await open_page()
	await give(state("bot",false))
	hub.take()
	act("control_take")
	await turn(2)
	assert(page.asked==1 and view.watch.grip==Grip.ASKING and hub.take().is_empty())
	page.grant(HOST_TICKET)
	await turn(3)
	assert(hub.take()==[[Out.TAKE,HOST_TICKET.to_ascii_buffer()]] and view.watch.grip==Grip.ASKING)
	# Trả lời HELLO hoặc lượt của người trước không phải là câu trả lời cho TAKE.
	await give(state("bot",false,{"code":"released","text":"Đã trả nhân vật lại cho bot."}))
	assert(view.watch.grip==Grip.ASKING)
	await give(state("yielding",true))
	act("mount")
	await turn(2)
	assert(view.watch.grip==Grip.ASKING and hub.take().is_empty())
	assert(hub.peer.put_packet(state("human",true,{"x":7500,"y":3300}))==OK)
	var moved := []
	for i in 10:
		await turn()
		moved.append_array(view.events.steering.filter(func(e): return e.has("spectator_position")))
	assert(view.link.ping==-1)
	assert(moved==[{"spectator_position":Vector2(7500,3300),"limit":100.0}],str(moved))
	assert(view.watch.grip==Grip.MINE and view.phase=="playing" and view.watch.active)
	var first := hub.take()
	# 688, 675, 50015, 50071 và nhịp 23 là của lúc đăng nhập và của worker.
	assert(packets(first)==[831],str(packets(first)))
	assert(body(first,831).get_string_from_utf8().begins_with("%d:"%BOT))
	act("motion",{"origin":Vector2(7500,3300),"target":Vector2(7600,3300),"path":"7500_3300|7600_3300"})
	act("location",{"point":Vector2(7500,3300)})
	act("cast",{"skill":1,"direction":2,"target":0,"point":Vector2(7500,3300)})
	await turn(4)
	var played := hub.take()
	assert(packets(played)==[107,45009],str(packets(played)))
	var move = Proto.decode("sprite_move_data",body(played,107),[1])
	assert(move[1]==BOT and move[2]==7500 and move[4]==7600 and move[6]=="7500_3300|7600_3300")
	# Vị trí đi theo nhịp 800 ms như client thường.
	assert(await until(func(): act("location",{"point":Vector2(7500,3300)}); return hub.sent.any(func(raw): return raw.decode_u16(5)==112)))
	hub.take()
	act("control_return")
	act("mount")
	driver.send_text(50046,"")
	await turn(3)
	assert(hub.take()==[[Out.RETURN,PackedByteArray()]] and view.watch.grip==Grip.RETURNING)
	await give(state("returning",false,{"code":"released","text":"Đã trả nhân vật lại cho bot."}))
	assert(view.watch.grip==Grip.RETURNING)
	await give(state("bot",false))
	assert(view.watch.grip==Grip.BOT and view.watch.note=="Đã trả nhân vật lại cho bot." and view.phase=="playing")
	act("mount")
	await turn(3)
	assert(hub.take().is_empty() and hub.greeted==1 and not HOST_TICKET in var_to_str(tap.last))
	close_page()
	print("PASS control: take, play and return on the same connection without loading again")
	return true

# Những gói làm server đóng phiên của bot, ghi ở ktmbot src/viewer/AGENTS.md.
func check_blocked() -> bool:
	await open_page()
	await give(state("bot",false))
	await take_over()
	for skill in [2,71,999]:
		act("cast",{"skill":skill,"direction":0,"target":0,"point":Vector2.ZERO})
		await turn()
		assert(view.events.casts==[{"result":4}],str(view.events.casts))
	act("shop",{"action":"buy","id":1,"count":100000})
	for op in ["leave","reconnect"]:
		driver.get_parent().perform(op,{})
	await turn(3)
	assert(hub.take().filter(func(r): return r[0]!=Out.PACKET or r[1].decode_u16(0) not in [112,613]).is_empty() and view.phase=="playing")
	# Hội thoại: trả lời được khi NPC còn đứng đó, NPC đi mất thì đóng.
	driver.population.residents[NPC] = {1:NPC,3:"Dã Tẩu"}
	await give(record(0,frame(50005,Proto.encode("g2_c_lua_npcdialog",{1:9,2:NPC,3:"Chào",4:{1:"Nhận"},6:false}))))
	assert(driver.talking==NPC)
	act("answer",{"id":9,"npc":NPC,"choice":1})
	await turn(3)
	assert(packets(hub.take())==[50006])
	await give(record(0,frame(50005,Proto.encode("g2_c_lua_npcdialog",{1:9,2:NPC,3:"Chào",4:{1:"Nhận"},6:false}))))
	driver.population.residents.erase(NPC)
	act("answer",{"id":9,"npc":NPC,"choice":1})
	await turn(3)
	assert(packets(hub.take()).is_empty() and driver.talking==0)
	# Từ lúc gửi 123 tới lúc nhận 123 không gói nào khác đi.
	act("portal",{"key":4,"map":35,"x":2218,"y":689,"attempt":1})
	act("mount")
	act("location",{"point":Vector2(1,1)})
	await turn(3)
	assert(hub.take().map(func(r): return r[1].decode_u16(0))==[123])
	await give(record(0,frame(123,Proto.encode("scmap_change",{1:BOT,2:4,3:35,4:2218,5:689,6:2,7:-1}))))
	assert(await until(func(): return view.phase=="playing" and driver.map_id==35))
	assert(view.watch.grip==Grip.MINE)
	hub.take()
	act("mount")
	await turn(2)
	assert(packets(hub.take())==[50046])
	# Server đòi đổi map (162): trả lời đúng một 123.
	await give(record(0,frame(162,("%d:6:7800:3400:0:0"%BOT).to_utf8_buffer())))
	await give(record(0,frame(162,("%d:6:7800:3400:0:0"%BOT).to_utf8_buffer())))
	assert(hub.take().map(func(r): return r[1].decode_u16(0)).filter(func(c): return c==123)==[123])
	await give(record(0,frame(123,Proto.encode("scmap_change",{1:BOT,2:-1,3:6,4:7800,5:3400,6:2,7:-1}))))
	assert(await until(func(): return view.phase=="playing" and driver.map_id==6))
	await give(control({"event":"dropped","command":1141,"code":"la-lam","text":"Không dùng được lệnh này khi đang điều khiển bot."}))
	assert(view.watch.note=="Không dùng được lệnh này khi đang điều khiển bot." and view.watch.grip==Grip.MINE)
	close_page()
	print("PASS control: unlearned casts, gone NPCs, huge purchases and packets during a map change stay home")
	return true

func check_refusals() -> bool:
	await open_page()
	await give(state("bot",false))
	hub.take()
	act("control_take")
	page.state = "error"
	page.error = "Bot này chưa bật tính năng điều khiển."
	await turn(2)
	assert(view.watch.grip==Grip.BOT and view.watch.note==page.error and hub.take().is_empty())
	# Câu từ chối mới hơn câu của worker thì phải thấy câu mới.
	await give(state("bot",false,{"code":"released","text":"Đã trả nhân vật lại cho bot."}))
	act("control_take")
	page.state = "error"
	page.error = "Phiên đăng nhập đã hết hạn."
	await turn(2)
	assert(view.watch.note==page.error)
	# Hủy khi trang còn đang xin vé: vé tới sau thì bỏ.
	act("control_take")
	await turn(2)
	act("control_return")
	page.grant("ve-bo")
	await turn(3)
	assert(view.watch.grip==Grip.BOT and hub.take().is_empty())
	for row in [["bot","busy",Grip.BOT],["human","taken",Grip.OTHER]]:
		act("control_take")
		page.grant(HOST_TICKET)
		await turn(3)
		await give(state(row[0],false,{"code":row[1],"text":"Lý do "+row[1]}))
		assert(view.watch.grip==row[2] and view.watch.note=="Lý do "+row[1],str([row,view.watch.grip,view.watch.note]))
		hub.take()
		await give(state("bot",false))
	# Hủy lúc bot đang dừng tay.
	act("control_take")
	page.grant(HOST_TICKET)
	await turn(3)
	await give(state("yielding",true))
	hub.take()
	act("control_return")
	await turn(2)
	assert(hub.take()==[[Out.RETURN,PackedByteArray()]] and view.watch.grip==Grip.RETURNING)
	await give(state("bot",false,{"code":"released"}))
	assert(view.watch.grip==Grip.BOT)
	# Hết giờ, bị thu quyền: về xem ngay, không gửi gì.
	for code in ["idle","stopped","session_ended"]:
		await take_over()
		await give(state("bot",false,{"code":code,"text":"Hết lượt "+code}))
		act("mount")
		await turn(2)
		assert(view.watch.grip==Grip.BOT and view.watch.note=="Hết lượt "+code)
		assert(driver.control.current_note(Time.get_ticks_msec()+60000)=="Hết lượt "+code)
		assert(hub.take().filter(func(r): return r[0]!=Out.PACKET or r[1].decode_u16(0) not in [112,613]).is_empty())
	# Xin lại: câu báo cũ mất ngay, kể cả lúc trang còn đang xin vé.
	act("control_take")
	await turn(2)
	assert(view.watch.grip==Grip.ASKING and view.watch.note=="")
	close_page()
	print("PASS control: refused, cancelled, idle and stopped turns explain themselves and send nothing")
	return true

func check_link_lost() -> bool:
	await open_page()
	await give(state("bot",false))
	await take_over()
	var asked := page.asked
	hub.peer.close(1001,"mang")
	assert(await until(func(): return page.asked==asked+1))
	assert(view.watch.grip==Grip.ASKING and "nối lại" in view.watch.note and view.watch.ended=="")
	page.grant("ve-moi","ve-xem-moi")
	assert(await until(func(): return hub.greeted==2 and hub.open() and hub.sent.size()>=2))
	assert(hub.take()==[[Out.HELLO,PackedByteArray()],[Out.TAKE,"ve-moi".to_ascii_buffer()]])
	assert(hub.peer.get_requested_url().ends_with("/watch/qa-bot"))
	# Kết nối mới gửi lại ảnh chụp, human luôn nằm sau LIVE.
	await give(state("human",false))
	assert(view.watch.grip==Grip.ASKING)
	await give(snapshot_records()+state("human",true))
	assert(await until(func(): return view.phase=="playing" and view.watch.grip==Grip.MINE))
	await turn(3)
	assert(packets(hub.take())==[831])
	# Hết hạn giữ chỗ mà không nối lại được: kết thúc như người xem mất kết nối.
	driver.control.grace_ms = 300
	hub.peer.close(1001,"mang")
	assert(await until(func(): return view.watch.ended!=""))
	assert(view.watch.ended=="Mất kết nối kênh xem" and view.watch.grip==Grip.NONE)
	close_page()
	print("PASS control: a lost link asks again, sends HELLO and TAKE together, and gives up after the grace time")
	return true

# Khung mục tiêu khi xem: đúng con bot đang đánh, chiêu hỏng không đổi sang con khác (KiemTheMobile#373).
func check_target() -> bool:
	var game = preload("res://src/game/module.gd").make()
	game.watch()
	root.add_child(game)
	var field = game.field
	game.desk.opened = true
	game.desk.read(Data.Frame.new())
	var session:Dictionary = game.desk.session.duplicate()
	session.casts = [{"result":7}]
	field.apply_motion([{"spectator_target":41}])
	field.receive_casts(session)
	assert(field.casting.selected==41)
	# Người chơi thật vẫn tự đổi mục tiêu như trước. Ở đây không có quái nào nên thành -1.
	field.spectating = false
	field.receive_casts(session)
	assert(field.casting.selected==-1)
	game.free()
	# Quái còn sống nhưng ra khỏi tầm thì server bỏ nó khỏi danh sách: khung phải ẩn, không đứng yên với máu cũ.
	var face = preload("res://src/ui/monster_face.gd").new()
	root.add_child(face)
	var near := {41:{1:41,2:"Gấu Con",4:0,5:5,9:134,10:134}}
	face.display(41,near,{},{},1000,true,true)
	assert(face.visible and face.role==41)
	face.display(41,{},{},{},1300,true,true)
	assert(not face.visible and face.role==-1)
	face.free()
	print("PASS spectator target: the bot's own target stays through a failed cast and hides once out of range")
	return true

# Phần game: cùng một cảnh, đổi quyền là đổi ngay trong khung, trả quyền thì bỏ việc đang làm dở.
func check_game() -> bool:
	var game = preload("res://src/game/module.gd").make()
	game.watch()
	root.add_child(game)
	var desk = game.desk
	var field = game.field
	desk.opened = true
	desk.surface.panels = {"shop":true,"bag":true}
	desk.order("mount")
	assert(desk.watching and field.spectating and desk.take_orders().is_empty())
	game.world.follow_grip(Grip.ASKING)
	assert(desk.watching)
	game.world.follow_grip(Grip.MINE)
	assert(not desk.watching and not field.spectating)
	desk.order("mount")
	field.motion.path = [Vector2(1,1)]
	field.skill_buttons.mode = field.skill_buttons.FARM
	field.motion.packet = {"origin":Vector2.ZERO}
	desk.take_views()
	game.world.targets.shortcut.target = {"id":7,"name":"Đại Lão Bạch"}
	game.world.targets.shortcut.approaching = 7
	game.world.targets.talk = 7
	game.world.follow_grip(Grip.RETURNING)
	# Khi xem không quét NPC nữa, nên nút nói chuyện còn sót sẽ treo mãi.
	assert(game.world.targets.shortcut.target.is_empty() and game.world.targets.shortcut.approaching==0 and game.world.targets.talk==0)
	assert(desk.watching and field.spectating and desk.take_orders().is_empty())
	assert(field.motion.path.is_empty() and field.skill_buttons.mode==0 and field.take_movement().is_empty())
	# Cửa hàng mở cho người chơi thì đóng, túi đồ xem tại chỗ được thì giữ.
	assert(desk.take_views().map(func(v): return [v.panel,v.data.get("panel")])==[["close","shop"]])
	field.hero = Vector2(1000,1000)
	field.apply_motion([{"spectator_position":Vector2(1100,1000),"limit":100.0}])
	assert(field.hero==Vector2(1100,1000))
	game.free()
	print("PASS control: the game opens and closes the character in place")
	return true

# Phần giao diện: nút và chữ theo từng quyền, bấm ra đúng thao tác.
func check_bar() -> bool:
	var view = preload("res://src/ui/view.gd").new()
	root.add_child(view)
	view.in_scene = true
	var wanted := {Grip.NONE:["","",""],Grip.BOT:["","Điều khiển","control_take"],Grip.ASKING:["Đang chờ bot dừng tay…","Hủy","control_return"],
		Grip.MINE:["Bạn đang điều khiển","Trả lại cho bot","control_return"],Grip.OTHER:["Người khác đang điều khiển","",""],
		Grip.RETURNING:["Đang trả lại cho bot…","",""]}
	var bar = view.watch_bar
	for grip in wanted:
		view.show_spectator({"name":"Bot","grip":grip,"note":""},grip!=Grip.MINE)
		var row:Array = wanted[grip]
		assert(bar.visible==(grip!=Grip.NONE) and bar.status.text==row[0] and bar.button.text==row[1])
		assert(bar.button.visible==(row[1]!="") and view.spectator.visible==(row[0]==""))
		bar.button.pressed.emit()
		assert(bar.drain()==([{"op":row[2]}] if row[2] else []))
		assert(view.watch_dim.dimmed(view.bottom.jump)==(grip!=Grip.MINE))
		assert(view.settings.quit_game.visible==(grip!=Grip.MINE))
	view.show_spectator({"name":"Bot","grip":Grip.BOT,"note":"Người khác đang điều khiển nhân vật này."},true)
	assert(bar.note.visible and bar.note.text.begins_with("Người khác"))
	view.show_spectator({"name":"Bot","grip":Grip.ASKING,"note":"Mất kết nối, đang nối lại để điều khiển tiếp…"},true)
	assert(bar.status.text=="Đang nối lại…" and bar.note.visible and bar.button.text=="Hủy")
	# Nằm sát mép trên, cách xa nhân vật ở giữa màn, và bảng thông báo phải tránh.
	bar.arrange(Vector2(1280,720))
	assert(bar.button.get_global_rect().end.y<=120 and bar.button.get_global_rect().get_center().x==640,str(bar.button.get_global_rect()))
	assert(bar.button.get_global_rect() in view.uncovered(Vector2(1280,720)))
	# Nền mờ của hội thoại phủ cả màn: nút vẫn bấm được. Bảng khác che nút thì không.
	view.show_spectator({"name":"Bot","grip":Grip.MINE,"note":""},false)
	view.dialogue.show()
	view.dialogue.layout(Vector2(1280,720))
	view.layers.arrange()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = bar.button.get_global_rect().get_center()
	bar._input(touch)
	bar._input(touch)
	assert(bar.drain()==[{"op":"control_return"}])
	var cover := ColorRect.new()
	view.layers.add_static(cover)
	cover.size = root.get_visible_rect().size
	bar._input(touch)
	assert(bar.drain().is_empty())
	view.free()
	print("PASS control: button, status and note for every grip")
	return true

# Phần flow: thao tác nào được phép theo quyền.
func check_flow() -> bool:
	var flow = preload("res://src/flow/module.gd").make()
	var setup = preload("res://src/flow/module.gd").Setup.new()
	setup.origin = "http://127.0.0.1"
	flow.start(setup)
	flow.rules.watch({"route":"ws://h/watch/a","ticket":TICKET})
	var now := Data.Frame.new()
	now.phase = "playing"
	now.link.role = BOT
	now.watch.active = true
	var allowed := func(op:String) -> bool: return flow.judge(op,{"op":op})==op
	for grip in Grip.values():
		now.watch.grip = grip
		flow.observe(now,0)
		var mine:bool = grip==Grip.MINE
		assert(allowed.call("control_take")==(grip==Grip.BOT) and allowed.call("control_return")==(grip in [Grip.ASKING,Grip.MINE]),str(grip))
		for op in ["mount","revive","sort_bag","open_map","talk_npc","quick_item","auto_fight","aim"]:
			assert(allowed.call(op)==mine,str([op,grip]))
		for op in ["open_bag","profile"]:
			assert(allowed.call(op),str([op,grip]))
		for op in ["login","select","leave","back_login"]:
			assert(not allowed.call(op),str([op,grip]))
		assert(allowed.call("exit_game")!=mine)
	print("PASS control: flow lets the controller play but never sign in, switch roles or quit")
	return true

func verify():
	var results := [check_target(),check_flow(),check_game(),check_bar(),await check_viewing(),await check_take_and_return(),await check_blocked(),await check_refusals(),await check_link_lost()]
	if results.all(func(r): return r==true):
		print("PASS spectator control")
		quit()
	else:
		print("FAIL spectator control ",results)
		quit(1)
