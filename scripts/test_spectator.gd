extends SceneTree

# Chế độ khán giả (#228, #237). Phát lại một luồng bản ghi giả qua WebSocket thật trên
# loopback: 104 tổng hợp, 123 sang bản đồ 35, quái 122, đòn 45022, máu 166,
# chết 183 và hồi sinh 119, cùng khung bot gửi lên 45009, 112, 107 và 413
# trích từ log QA full20-m. Kiểm bản đồ được dựng, đường đi của nhân vật,
# số byte gửi lên bằng 0 và thông báo khi kênh kết thúc. Mỗi đòn chỉ phát
# một lần theo 45010 server gửi, không theo 45009 bot gửi lên (#236).
const SpectatorLink = preload("res://src/infra/network/spectator_link.gd")
const Link = preload("res://src/infra/network/link.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Connection = preload("res://src/infra/network/session.gd")
const Flow = preload("res://src/flow/session_rules.gd")
const Motion = preload("res://src/game/motion.gd")
const BOT := 200108
const TICKET := "qa-ticket_01.x~"

class Channel:
	var queued := []
	var status := WebSocketPeer.STATE_OPEN
	var puts := 0
	var closes := 0
	var supported_protocols := PackedStringArray()
	var inbound_buffer_size := 0
	var max_queued_packets := 0
	var is_text := false
	var code := -1
	var reason := ""

	func poll():
		pass
	func get_ready_state() -> int:
		return status
	func get_available_packet_count() -> int:
		return queued.size()
	func get_packet() -> PackedByteArray:
		var next = queued.pop_front()
		is_text = next is String
		return next.to_utf8_buffer() if is_text else next
	func get_packet_error() -> Error:
		return OK
	func was_string_packet() -> bool:
		return is_text
	func put_packet(_data:PackedByteArray) -> Error:
		puts += 1
		return OK
	func get_close_code() -> int:
		return code
	func get_close_reason() -> String:
		return reason
	func close(_code:=1000,_reason:=""):
		closes += 1
		status = WebSocketPeer.STATE_CLOSED

static func frame(command:int,body:PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(6)
	out.encode_u32(0,body.size()+2)
	out.encode_u16(4,command)
	return out+body

static func record(kind:int,content:PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([kind,0,0,0,0])
	out.encode_u32(1,content.size())
	return out+content

func fixture() -> Array:
	var path:String = (get_script() as Script).resource_path.get_base_dir().path_join("reference/spectator-wire.jsonl")
	var rows := []
	for line in FileAccess.get_file_as_string(path).split("\n",false):
		var row:Dictionary = JSON.parse_string(line)
		rows.append([SpectatorLink.Record.BOT if row.kind=="C" else SpectatorLink.Record.SERVER,int(row.cmd),row.hex.hex_decode()])
	assert(rows.size()==25)
	return rows

func check_rules() -> bool:
	for route in ["ws://192.168.1.24:8727/watch/bot-1","wss://dash.example/watch/a?x=1","ws://[::1]:9/w"]:
		assert(SpectatorLink.valid_route(route),str(route))
	for route in [null,5,"","ws://","http://h/watch","ws://a b/","ws://user@h/","ws://h/#x","ws://h/\u00e9",
			"ws://?x"]:
		assert(not SpectatorLink.valid_route(route),str(route))
	for ticket in [null,"",TICKET]:
		assert(SpectatorLink.valid_ticket(ticket))
	for ticket in [5,"a b","vé","a,b","x".repeat(513)]:
		assert(not SpectatorLink.valid_ticket(ticket))
	var link := SpectatorLink.new()
	assert(not link.open(0,0))
	assert(not link.configure("http://h/",TICKET) and link.endpoint.is_empty())
	assert(link.configure("ws://h:1/watch/bot",TICKET))
	assert(link.channel.supported_protocols==PackedStringArray(["ktm-watch",TICKET]))
	assert(not link.configure("ws://h:1/other",null))
	var plain := SpectatorLink.new()
	assert(plain.configure("ws://h:1/watch/bot",null) and plain.channel.supported_protocols==PackedStringArray(["ktm-watch"]))
	var flow := Flow.new()
	assert(flow.watch({})=="" and flow.watch({"route":""})=="" and not flow.spectating)
	assert(flow.decide({"op":"login"})=="login")
	assert(flow.watch({"route":"ws://h/watch/a","ticket":TICKET})=="watch" and flow.spectating)
	assert(flow.spectator=={"route":"ws://h/watch/a","ticket":TICKET})
	for op in ["login","select","motion","cast","portal","travel","team","chat","revive","leave","shop","voice_send",
			"bag_modify","use_items","bag_action","sort_bag","stall","attributes","swap_set","title","portrait","pk_mode",
			"distribute","warehouse"]:
		assert(flow.decide({"op":op})=="",op)
	# #237: bags, character and skill panels open locally, only to look.
	for op in ["open_bag","profile","tree","inspect_item"]:
		assert(flow.decide({"op":op})==op,op)
	assert(flow.decide({"op":"book"})=="book" and flow.decide({"op":"exit_game"})=="exit_game")
	# The content check and a map pack can still be retried.
	assert(flow.decide({"op":"retry"})=="retry" and flow.decide({"op":"retry_scene_pack","serial":1})=="retry_scene_pack")
	assert(flow.watch({"route":"ws://h/watch/b"})=="")
	for row in [["",""],["eof","Mất kết nối kênh xem"],["connect","Không kết nối được kênh xem"],["timeout","Kênh xem không phản hồi"],
			["receive","Dữ liệu kênh xem bị lỗi"],["full","Kết nối xem bị chậm"]]:
		assert(SpectatorLink.end_text(row[0])==row[1] or row[0].is_empty())
	for row in [["bot đã dừng","Bot đã dừng"],["bot mất kết nối","Bot mất kết nối"],["chậm","Kết nối xem bị chậm"],
			["bot không online","Bot không online"],["lỗi khác\n","Kết thúc xem: lỗi khác"]]:
		assert(SpectatorLink.end_text("end",row[0])==row[1],str(row))
	print("PASS spectator route, ticket, flow decisions and end reasons")
	return true

func open_link() -> SpectatorLink:
	var link := SpectatorLink.new()
	link.channel = Channel.new()
	link.state = Link.State.OPEN
	return link

func check_records() -> bool:
	var sent := Link.total_sent
	var link := open_link()
	var a := record(0,frame(104,PackedByteArray([8,1])))
	var b := record(1,frame(107,PackedByteArray([8,2])))
	var joined := a+b+record(2,PackedByteArray())+record(3,"bot đã dừng".to_utf8_buffer())
	link.channel.queued = [joined.slice(0,3),joined.slice(3,a.size()+2),joined.slice(a.size()+2)]
	assert(link.poll(0))
	assert(link.records.size()==4 and link.live and link.pending.is_empty())
	assert(link.messages==3 and link.record_count==4 and link.received_bytes==joined.size())
	assert(link.take_record()==[0,frame(104,PackedByteArray([8,1]))])
	assert(link.take_record()==[1,frame(107,PackedByteArray([8,2]))])
	assert(link.take_record()==[2,PackedByteArray()])
	assert(link.take_record()[0]==3 and link.take_record().is_empty() and link.queued_bytes==0)
	assert(link.write(frame(23,PackedByteArray([1])))==ERR_UNAUTHORIZED and link.refused==1)
	assert(link.channel.puts==0 and Link.total_sent==sent)
	for invalid in [PackedByteArray([5,0,0,0,0]),PackedByteArray([4,1,4,0,0]),PackedByteArray([0,2,0,0,0,1,2]),PackedByteArray([3,0,4,0,0]),"text"]:
		var broken := open_link()
		broken.channel.queued = [a,invalid]
		assert(not broken.poll(1) and broken.reason=="receive" and broken.records.size()==1)
	var closed := open_link()
	closed.channel.queued = [b]
	closed.channel.status = WebSocketPeer.STATE_CLOSED
	closed.channel.code = 4001
	closed.channel.reason = "viewer replaced"
	assert(not closed.poll(2) and closed.reason=="eof" and closed.records.size()==1 and closed.closed_ms>=0)
	closed.opened_ms = 10000
	closed.closed_ms = 12500
	# #240: the close code and reason, counts and duration for the page and console.
	var line:String = closed.diagnosis()
	assert(line.begins_with("reason=eof code=4001 ws_reason=\"viewer replaced\" bytes=%d messages=1 records=1 connected_ms=2500"%b.size()),line)
	var text:String = closed.diagnosis_text()
	assert(text.begins_with("Lý do: eof\nMã đóng WebSocket: 4001 (viewer replaced)\nĐã nhận %d byte, 1 khung, 1 bản ghi\nThời gian kết nối: 2.5 giây"%b.size()),text)
	var cut := open_link()
	cut.channel.queued = [a]
	cut.channel.status = WebSocketPeer.STATE_CLOSED
	assert(not cut.poll(2) and cut.diagnosis().begins_with("reason=eof code=-1 ws_reason=\"\" bytes=%d messages=1 records=1 connected_ms=-1"%a.size()),cut.diagnosis())
	assert("Mã đóng WebSocket: không nhận được khung đóng" in cut.diagnosis_text() and "kết nối: ?" in cut.diagnosis_text())
	var silent := SpectatorLink.new()
	assert(silent.configure("ws://127.0.0.1:9/watch/x",null) and silent.open(0,10))
	silent.channel = Channel.new()
	silent.channel.status = WebSocketPeer.STATE_CONNECTING
	assert(silent.poll(15009) and not silent.poll(15010) and silent.reason=="timeout")
	assert(silent.diagnosis().begins_with("reason=timeout code=-1 ws_reason=\"\" bytes=0 messages=0 records=0 connected_ms="),silent.diagnosis())
	var full := open_link()
	var big := PackedByteArray()
	big.resize(130000)
	for i in SpectatorLink.LIMIT/130000+1:
		full.channel.queued.append(record(0,frame(166,big)))
	assert(not full.poll(3) and full.reason=="full")
	print("PASS spectator records across messages, refused writes, closing reasons and backlog limit")
	return true

# One WebSocket server on loopback stands in for the dashboard.
class Dashboard:
	var listener := TCPServer.new()
	var peer := WebSocketPeer.new()
	var accepted := false
	var received := 0

	func start() -> int:
		assert(listener.listen(0,"127.0.0.1")==OK)
		peer.supported_protocols = PackedStringArray(["ktm-watch"])
		# Room for a whole large snapshot sent in one burst.
		peer.outbound_buffer_size = 33554432
		peer.max_queued_packets = 65536
		return listener.get_local_port()

	func poll():
		if not accepted and listener.is_connection_available():
			assert(peer.accept_stream(listener.take_connection())==OK)
			accepted = true
		if accepted:
			peer.poll()
			while peer.get_available_packet_count():
				received += peer.get_packet().size()

	func open() -> bool:
		return accepted and peer.get_ready_state()==WebSocketPeer.STATE_OPEN

class Seen:
	var phases := []
	var steering := []
	var casts := []
	var skills := []
	var hits := []
	var profiles := []
	var data := {}

	func take(snapshot:Dictionary):
		data = snapshot
		if phases.is_empty() or phases.back()!=snapshot.phase:
			phases.append(snapshot.phase)
		steering.append_array(snapshot.steering)
		casts.append_array(snapshot.casts)
		skills.append_array(snapshot.skill_events)
		hits.append_array(snapshot.hits)
		profiles.append_array(snapshot.profiles)

func step(connection,dashboard:Dashboard,seen:Seen):
	await process_frame
	dashboard.poll()
	seen.take(connection.snapshot())

# The 45010 the server sends for a bot 45009: role, direction, skill and point.
func cast_echo(request:PackedByteArray) -> PackedByteArray:
	var use = Proto.decode("c2_g_use_skill",request,[1])
	return Proto.encode("g2_c_use_skill",{1:BOT,2:use[2],3:use[1],4:use[4],5:use[5]})

func role_data(map:=6,point:=Vector2i(7800,3400)) -> PackedByteArray:
	return Proto.encode("role_data",{1:BOT,2:"QA-Bot",3:0,4:1,5:12,12:map,13:point.x,14:point.y,15:2,
		16:200,17:250,18:50,19:60,20:30,21:40,50:20})

func watch(dashboard:Dashboard,seen:Seen,ticket=TICKET):
	var connection = Connection.new()
	root.add_child(connection)
	connection.perform("watch",{"route":"ws://127.0.0.1:%d/watch/qa-bot"%dashboard.start(),"ticket":ticket})
	assert(connection.driver.spectating and connection.phase=="entering")
	for i in 300:
		await step(connection,dashboard,seen)
		if dashboard.open() and connection.driver.socket.state==Link.State.OPEN:
			break
	assert(dashboard.open() and dashboard.peer.get_selected_protocol()=="ktm-watch")
	assert(dashboard.peer.get_requested_url().ends_with("/watch/qa-bot"))
	return connection

# Play the stream as main does: load each pending map, then resume.
func play(connection,dashboard:Dashboard,seen:Seen,stream:PackedByteArray,maps:int) -> Array:
	var driver = connection.driver
	# Several records per message and a record split over two messages.
	var cut := stream.size()/3
	assert(dashboard.peer.put_packet(stream.slice(0,cut))==OK)
	assert(dashboard.peer.put_packet(stream.slice(cut))==OK)
	var loaded := []
	for i in 600:
		await step(connection,dashboard,seen)
		if connection.phase=="loading_region" and connection.pending_map()>0:
			var id:int = connection.pending_map()
			# The rest of the stream waits while the map loads.
			for wait in 3:
				await step(connection,dashboard,seen)
				assert(connection.phase=="loading_region" and not driver.active)
			loaded.append([id,driver.spawn,driver.socket.backlog()+driver.spectator_frames.size()])
			await connection.finish_region(true)
			assert(connection.phase=="playing" and driver.active,str(connection.phase))
			seen.take(connection.snapshot())
		if loaded.size()==maps and driver.socket.backlog()==0 and driver.spectator_frames.is_empty():
			break
	for i in 4:
		await step(connection,dashboard,seen)
	return loaded

func check_replay() -> bool:
	var sent := Link.total_sent
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen)
	var driver = connection.driver
	var stream := PackedByteArray()
	# Snapshot: frames before the bot's 104 never build anything. The bot
	# last reported itself at (7810, 3390) on map 6.
	stream += record(0,frame(166,PackedByteArray([8,1,16,5])))
	stream += record(0,frame(104,role_data()))
	stream += record(0,frame(105,("%d:1"%BOT).to_utf8_buffer()))
	stream += record(1,frame(112,Proto.encode("sprite_position_data",{1:BOT,2:6,3:7810,4:3390})))
	stream += record(2,PackedByteArray())
	# Live: map change to 35, monsters, the bot's casts, hits, walk and stop.
	for row in fixture():
		stream += record(row[0],frame(row[1],row[2]))
		if row[0]==SpectatorLink.Record.BOT and row[1]==45009:
			# The server answers each request with its own 45010 for the bot (#236).
			stream += record(0,frame(45010,cast_echo(row[2])))
	stream += record(0,frame(183,str(BOT).to_utf8_buffer()))
	stream += record(0,frame(119,Proto.encode("monster_realive_data",{1:BOT,2:960,3:910,4:5,5:0,6:180,7:50,8:30})))
	var loaded:Array = await play(connection,dashboard,seen,stream,2)
	assert(loaded.map(func(r): return r.slice(0,2))==[[6,Vector2(7810,3390)],[35,Vector2(2218,689)]],str(loaded))
	assert(loaded[0][2]>0 and loaded[1][2]>0)
	assert(driver.map_id==35 and driver.character[12]==35 and driver.role_name=="QA-Bot")
	assert(seen.data.phase=="playing" and seen.data.name=="QA-Bot" and seen.data.local_id==BOT)
	assert(seen.data.spectator=={"name":"QA-Bot","ended":"","detail":"","attributes":{},"rejoining":false,"loading":{},
		"grip":0,"note":"","lost":false})
	assert(seen.data.ping==-1)
	assert(seen.phases==["entering","loading_region","playing","loading_region","playing"],str(seen.phases))
	assert(driver.spectator_live and not driver.catching_up)
	# The walk and its stop both waited for the map: the bot stands there at once.
	assert(seen.steering.filter(func(e): return e.has("from")).is_empty())
	var stood:Array = seen.steering.filter(func(e): return e.has("continue_from"))
	assert(stood==[{"continue_from":Vector2(958,908)}],str(stood))
	var stop:Array = seen.steering.filter(func(e): return e.has("stop") and not e.has("revive"))
	assert(stop.size()==1 and stop[0].stop==Vector2(958,908) and stop[0].direction==4 and not stop[0].has("peer"))
	var place:Array = seen.steering.filter(func(e): return e.has("spectator_position"))
	assert(place.size()==1 and place[0].spectator_position==Vector2(958,908))
	var revive:Array = seen.steering.filter(func(e): return e.has("revive"))
	assert(revive.size()==1 and revive[0].stop==Vector2(960,910) and revive[0].direction==5)
	# Two requests and two 45010 from the server: one attack each, as in Unity
	# KTTCPSkilManager.cs:245-274. The bot's 45009 alone plays nothing.
	var own:Array = seen.skills.filter(func(r): return r[1]==BOT and r[3]==1 and r[4]==958 and r[5]==908)
	assert(own.size()==2 and own.all(func(r): return r[2]==4),str(own))
	# Khung mục tiêu theo con quái bot nhắm trong 45009 (KiemTheMobile#373).
	var aims:Array = seen.steering.filter(func(e): return e.has("spectator_target"))
	assert(aims.size()==2 and aims.all(func(e): return driver.population.monsters.has(e.spectator_target)),str(aims))
	var attacks:Array = seen.casts.filter(func(c): return c.has("id"))
	assert(attacks.size()==2 and attacks.all(func(c): return c.id==1 and c.facing==4 and c.point==Vector2(958,908)),str(attacks))
	# Four monsters on map 35, one of them revived, and a hit by the bot.
	assert(driver.population.monsters.size()==4,str(driver.population.monsters.keys()))
	assert(seen.hits.size()>=1)
	# 166 set the limits to 200, then the revive restored 180 life.
	assert(seen.data.vitals.values[0]==180 and seen.data.vitals.limits[0]==200 and seen.data.vitals.level==12)
	# Live bot movement goes to the local leader, not to another player.
	var moved := record(1,frame(107,fixture().filter(func(r): return r[1]==107)[0][2]))
	assert(dashboard.peer.put_packet(moved)==OK)
	for i in 30:
		await step(connection,dashboard,seen)
	var walk:Array = seen.steering.filter(func(e): return e.has("from"))
	assert(walk.size()==1 and not walk[0].has("peer"))
	assert(walk[0].from==Vector2(958,908) and walk[0].to==Vector2(965,792) and walk[0].nodes=="958_908|965_792")
	# Spectator actions never reach the driver.
	connection.perform("motion",{"origin":Vector2(1,1),"target":Vector2(2,2),"path":"1_1|2_2"})
	connection.perform("location",{"point":Vector2(1,1)})
	connection.perform("cast",{"skill":1,"direction":0,"target":0,"point":Vector2(1,1)})
	connection.perform("leave",{})
	assert(connection.phase=="playing" and driver.active)
	assert(dashboard.peer.put_packet(record(3,"bot đã dừng".to_utf8_buffer()))==OK)
	for i in 120:
		await step(connection,dashboard,seen)
		if seen.data.spectator.ended:
			break
	assert(seen.data.spectator.ended=="Bot đã dừng" and seen.data.phase=="playing")
	var detail:String = seen.data.spectator.detail
	assert(detail.begins_with("Lý do: end\nMã đóng WebSocket: không nhận được khung đóng\nĐã nhận %d byte, "%(stream.size()+moved.size()+5+"bot đã dừng".to_utf8_buffer().size())),detail)
	for i in 30:
		await step(connection,dashboard,seen)
	# Nothing went up: no packet at the dashboard, no byte counted, no write tried.
	assert(dashboard.received==0 and Link.total_sent==sent and driver.socket.refused==0)
	assert(driver.socket.state==Link.State.CLOSED)
	print("PASS spectator replay maps ",loaded.map(func(r): return r[0]),", bot path, casts, hits, death and revival, ",
		Link.total_sent-sent," bytes sent, end: ",seen.data.spectator.ended)
	connection.queue_free()
	dashboard.listener.stop()
	return true

# A snapshot that already left the login map loads only the current one.
func check_catch_up() -> bool:
	var sent := Link.total_sent
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen)
	var rows := fixture()
	var stream := record(0,frame(104,role_data()))
	for row in rows.slice(0,16):
		stream += record(row[0],frame(row[1],row[2]))
	stream += record(2,PackedByteArray())
	var loaded:Array = await play(connection,dashboard,seen,stream,1)
	assert(loaded.map(func(r): return r.slice(0,2))==[[35,Vector2(958,908)]],str(loaded))
	assert(seen.phases==["entering","loading_region","playing"],str(seen.phases))
	# Past casts, hits and walks are not replayed, but the world and the role are kept.
	assert(seen.casts.is_empty() and seen.hits.is_empty() and seen.steering.is_empty())
	assert(connection.driver.population.monsters.size()==4 and connection.driver.character[16]==200)
	assert(dashboard.received==0 and Link.total_sent==sent and connection.driver.socket.refused==0)
	print("PASS spectator snapshot catch-up loads map ",loaded[0][0]," at the last bot position ",loaded[0][1])
	connection.queue_free()
	dashboard.listener.stop()
	return true

# The bot enters the game again after a quiet gap: a new 104 on another map.
func check_rejoin() -> bool:
	var sent := Link.total_sent
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen)
	var driver = connection.driver
	var monsters:Array = fixture().filter(func(r): return r[1]==122)
	var first := record(0,frame(104,role_data()))+record(2,PackedByteArray())
	first += record(0,frame(122,monsters[0][2]))+record(0,frame(166,fixture()[1][2]))
	var loaded:Array = await play(connection,dashboard,seen,first,1)
	assert(loaded.map(func(r): return r.slice(0,2))==[[6,Vector2(7800,3400)]],str(loaded))
	var old:Array = driver.population.monsters.keys()
	assert(old.size()==1 and connection.phase=="playing")
	# No message for more than three seconds: the label appears, the view stays.
	var quiet := Time.get_ticks_msec()
	while not seen.data.spectator.rejoining and Time.get_ticks_msec()-quiet<6000:
		await step(connection,dashboard,seen)
	var waited:int = Time.get_ticks_msec()-driver.socket.received_ms
	assert(seen.data.spectator.rejoining and waited>3000 and waited<4500,str(waited))
	assert(seen.data.phase=="playing" and seen.data.spectator.ended.is_empty() and driver.spectating)
	seen.phases = ["playing"]
	var second := record(0,frame(104,role_data(35,Vector2i(2218,689))))
	second += record(0,frame(122,monsters[2][2]))
	loaded = await play(connection,dashboard,seen,second,1)
	assert(loaded.map(func(r): return r.slice(0,2))==[[35,Vector2(2218,689)]],str(loaded))
	assert(seen.phases==["playing","loading_region","playing"],str(seen.phases))
	assert(driver.map_id==35 and driver.character[12]==35 and driver.character[13]==2218 and driver.character[14]==689)
	# The old session's monster is gone and only the new one is on map 35.
	var now:Array = driver.population.monsters.keys()
	assert(now.size()==1 and not old[0] in now,str(now))
	assert(not seen.data.spectator.rejoining and seen.data.spectator.name=="QA-Bot")
	assert(dashboard.received==0 and Link.total_sent==sent and driver.socket.refused==0)
	print("PASS spectator rejoin after a ",waited," ms gap: map 6 to 35 at (2218, 689), old monsters cleared, 0 bytes sent")
	connection.queue_free()
	dashboard.listener.stop()
	return true

# A bot idle for hours: 150 000 snapshot frames before the live marker, sent
# as the dashboard does in 64 KiB chunks at once.
func check_large_snapshot() -> bool:
	var sent := Link.total_sent
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen)
	var driver = connection.driver
	var stream := record(0,frame(104,role_data()))
	# Mostly 166 for the bot, its life moving between two values, and every
	# tenth frame a 112 the bot sent up.
	var lives := [180,181].map(func(hp): return record(0,frame(166,Proto.encode("sprite_life_change_data",
		{1:BOT,2:hp,3:100,4:500,5:200,6:100,7:500}))))
	var last := Vector2i.ZERO
	var hp := 0
	for i in 150000:
		if i%10==9:
			last = Vector2i(7000+i%977,3000+i%613)
			stream.append_array(record(1,frame(112,Proto.encode("sprite_position_data",{1:BOT,2:6,3:last.x,4:last.y}))))
		else:
			hp = 180+i%2
			stream.append_array(lives[i%2])
	stream.append_array(record(2,PackedByteArray()))
	var started := Time.get_ticks_msec()
	for offset in range(0,stream.size(),65536):
		assert(dashboard.peer.put_packet(stream.slice(offset,offset+65536))==OK)
	var progress := {}
	var texts := {}
	while connection.phase!="loading_region" and Time.get_ticks_msec()-started<20000:
		await step(connection,dashboard,seen)
		var loading:Dictionary = seen.data.get("spectator",{}).get("loading",{})
		if loading:
			progress = loading
			texts[preload("res://src/flow/spectator_progress.gd").text(loading)] = true
		assert(seen.data.steering.is_empty() and seen.data.casts.is_empty())
	var entered := Time.get_ticks_msec()-started
	assert(connection.phase=="loading_region" and connection.pending_map()==6,connection.phase)
	assert(entered<=5000,str(entered))
	assert(driver.spawn==Vector2(last) and driver.character[13]==last.x and driver.character[14]==last.y,str(driver.spawn))
	assert(driver.character[16]==hp and driver.character[17]==200,str([driver.character[16],hp]))
	# The 104 and 150 000 frames; progress moved and counted this link's bytes only.
	assert(driver.catch_up_frames==150001 and texts.size()>=2 and progress.bytes<=stream.size(),str(progress))
	await connection.finish_region(true)
	for i in 4:
		await step(connection,dashboard,seen)
	assert(connection.phase=="playing" and seen.data.steering.is_empty())
	assert(dashboard.received==0 and Link.total_sent==sent and driver.socket.refused==0)
	print("PASS spectator snapshot of 150000 frames (",stream.size()," bytes) entered the scene in ",entered,
		" ms at the last 112 ",last,", progress ",texts.keys().back(),", 0 bytes sent")
	connection.queue_free()
	dashboard.listener.stop()
	return true

# 50001: KeyValuePair<RoleAttributes,bool>, true when the server opens the panel.
static func attributes(stats:Dictionary,open:bool) -> PackedByteArray:
	var inner := Proto.encode("role_attributes",stats)
	assert(inner.size()<128)
	return PackedByteArray([0x0a,inner.size()])+inner+PackedByteArray([0x10,1 if open else 0])

# 45000: KeyValuePair<int,List<SkillData>>, the points left and every skill.
static func skills(points:int,levels:Dictionary) -> PackedByteArray:
	var out := PackedByteArray([0x08,points])
	for id in levels:
		var row := Proto.encode("skill_data",{1:id,2:levels[id]})
		out += PackedByteArray([0x12,row.size()])+row
	return out

# #237: the hub sends the bot's state frames of the whole session after its
# 104 and before the last map entry. The spectator applies them like the
# bot, keeps the newest attributes for the character panel without opening
# it, follows live updates and never sends anything.
func check_panels() -> bool:
	var sent := Link.total_sent
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen)
	var driver = connection.driver
	var role:Dictionary = Proto.decode("role_data",role_data(),[1])
	role[27] = [{1:501,2:1001,3:3,9:1}]
	var stream := record(0,frame(104,Proto.encode("role_data",role)))
	stream += record(0,frame(45000,skills(3,{100:5})))
	stream += record(0,frame(50001,attributes({1:4,2:120},true)))
	stream += record(0,frame(130,Proto.encode("add_goods_data",{1:BOT,2:502,3:1002,5:2,7:0,11:1,13:-1})))
	stream += record(0,frame(138,("%d:1500:20"%BOT).to_utf8_buffer()))
	stream += record(0,frame(141,("%d:13:100:5000:0"%BOT).to_utf8_buffer()))
	for row in fixture().slice(0,16):
		stream += record(row[0],frame(row[1],row[2]))
	stream += record(2,PackedByteArray())
	var loaded:Array = await play(connection,dashboard,seen,stream,1)
	assert(loaded.map(func(r): return r[0])==[35],str(loaded))
	assert(seen.data.spectator.attributes.get(1)==4 and seen.data.spectator.attributes.get(2)==120,str(seen.data.spectator))
	# 45000 writes the points left to 49 and the skills to 28.
	assert(driver.character[49]==3 and driver.character[28].size()==1 and driver.character[28][0][2]==5)
	assert(seen.data.money==1500 and seen.data.locked==20 and seen.data.vitals.level==13,str([seen.data.money,seen.data.vitals.level]))
	var owned:Array = driver.character[27].map(func(item): return item[1])
	assert(501 in owned and 502 in owned,str(owned))
	# Live: the bot spent its points, learned a level and earned silver.
	var live := record(0,frame(50001,attributes({1:0,2:130},false)))
	live += record(0,frame(45000,skills(2,{100:6})))
	live += record(0,frame(138,("%d:1600:20"%BOT).to_utf8_buffer()))
	assert(dashboard.peer.put_packet(live)==OK)
	for i in 60:
		await step(connection,dashboard,seen)
		if seen.data.money==1600 and seen.data.spectator.attributes.get(1)==0:
			break
	assert(seen.data.spectator.attributes.get(1)==0 and seen.data.spectator.attributes.get(2)==130)
	assert(driver.character[49]==2 and driver.character[28][0][2]==6 and seen.data.money==1600)
	# The panel is never opened by the bot's own 50001.
	assert(seen.profiles.size()>=1 and seen.profiles.all(func(r): return r[2]==false),str(seen.profiles))
	# Panel actions never reach the driver.
	connection.perform("attributes",{"points":[1,0,0,0]})
	connection.perform("profile",{})
	connection.perform("bag_modify",{"action":"unequip","item":{"db":501}})
	connection.perform("distribute",{})
	assert(dashboard.received==0 and Link.total_sent==sent and driver.socket.refused==0)
	print("PASS spectator panels: skill level ",driver.character[28][0][2],", points ",driver.character[49],", attributes ",
		seen.data.spectator.attributes,", silver ",seen.data.money,", level ",seen.data.vitals.level,", 0 bytes sent")
	connection.queue_free()
	dashboard.listener.stop()
	return true

# #237, KiemTheMobile#295: đang xem thì nút làm thay đổi nhân vật mờ đi và không nhận bấm; được giao điều khiển thì như cũ.
func check_read_only() -> bool:
	var view = preload("res://src/ui/view.gd").new()
	root.add_child(view)
	var bag = view.bag
	var profile = view.profile
	var tree = view.skill_tree
	tree.display({"names":["Kỹ năng"],"selected":0,"remaining":3,"changed":false,"rows":[{"icon":"","learned":true,
		"name":"Kiếm","short":"","bonus":0,"display":"5/10","buttons":true,"more":true,"less":false}]})
	view.watch_dim.apply(true)
	var acting := [bag.sell,bag.sort_button,bag.deposits[1],bag.deposits[2],profile.swap,profile.face,profile.mode,profile.tabs.repair,
		profile.titles.apply,profile.allocation.accept,profile.allocation.reset,tree.apply,tree.keys,tree.cells[0].more,
		tree.cells[0].less,view.quick_items.bar,view.auto_panel.launch,view.mount,view.bottom.jump,view.bottom.sit]
	for row in profile.allocation.rows:
		acting.append_array([row[1],row[2]])
	for button in acting:
		assert(is_equal_approx(button.modulate.a,view.watch_dim.FAINT) and button.mouse_filter==Control.MOUSE_FILTER_IGNORE,str(button))
	for button in [profile.launch,tree.launch,view.book.launch,view.settings.launch,view.top_functions.buttons[4]]:
		assert(button.modulate.a==1.0,str(button))
	assert(tree.points.text=="3" and tree.cells[0].level.text=="5/10")
	view.watch_dim.apply(false)
	for button in acting:
		assert(button.modulate.a==1.0 and button.mouse_filter!=Control.MOUSE_FILTER_IGNORE,str(button))
	# The bot's own attributes update an open panel but never open it.
	var stats := {}
	for i in range(1,17):
		stats[i] = i
	stats[17] = {}
	profile.receive({1:stats,2:false})
	assert(not profile.panel.visible)
	profile.receive({1:stats,2:true})
	assert(profile.panel.visible and profile.allocation.stats==stats)
	view.free()
	print("PASS spectator dims selling, sorting, swapping, allocation, titles, repair and skill buttons, and gives them back")
	return true

func check_dropped() -> bool:
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen,null)
	assert(dashboard.peer.put_packet(record(0,frame(166,PackedByteArray([8,1,16,5]))))==OK)
	for i in 30:
		await step(connection,dashboard,seen)
	dashboard.peer.close(4001,"viewer replaced")
	for i in 300:
		await step(connection,dashboard,seen)
		if seen.data.get("spectator",{}).get("ended"):
			break
	assert(seen.data.spectator.ended=="Mất kết nối kênh xem" and connection.phase=="entering")
	# #240: a close from the dashboard keeps its code and reason for the page.
	var detail:String = seen.data.spectator.detail
	assert(detail.begins_with("Lý do: eof\nMã đóng WebSocket: 4001 (viewer replaced)\nĐã nhận 15 byte, 1 khung, 1 bản ghi\nThời gian kết nối: "),detail)
	assert(connection.driver.socket.diagnosis().begins_with("reason=eof code=4001 ws_reason=\"viewer replaced\" bytes=15 messages=1 records=1 connected_ms="))
	var invalid = Connection.new()
	root.add_child(invalid)
	invalid.perform("watch",{"route":"http://127.0.0.1/watch","ticket":null})
	await process_frame
	assert(invalid.snapshot().spectator.ended=="Đường dẫn xem không hợp lệ")
	print("PASS spectator lost connection with its close code and invalid route: ",detail.replace("\n"," | "))
	connection.queue_free()
	invalid.queue_free()
	dashboard.listener.stop()
	return true

func check_motion() -> bool:
	var rows := fixture().filter(func(r): return r[1]==107)
	var move = Proto.decode("sprite_move_data",rows[0][2],[1])
	var motion := Motion.new()
	var event := {"from":Vector2(move[2],move[3]),"to":Vector2(move[4],move[5]),"nodes":move[6],"walk":false}
	var hero := motion.redirect(null,Vector2(2218,689),event)
	assert(hero==Vector2(958,908))
	for i in 200:
		hero = motion.integrate(hero,20,0.05)
	assert(hero==Vector2(965,792) and motion.path.is_empty())
	var field = preload("res://src/game/field.gd").new()
	field.hero = Vector2(1000,1000)
	field.apply_motion([{"spectator_position":Vector2(1100,1000)}])
	assert(field.hero==Vector2(1000,1000))
	field.apply_motion([{"spectator_position":Vector2(1300,1000)}])
	assert(field.hero==Vector2(1300,1000))
	field.spectating = true
	field.online = true
	assert(field.queue_cast(0)=="" and field.start_route({"path":[Vector2(1,1),Vector2(2,2)]}).is_empty())
	assert(field.take_movement().is_empty() and not field.touch_drop(Vector2.ZERO))
	field.free()
	print("PASS spectator path follows the bot 107 to (965, 792) and position drift correction")
	return true

func _initialize():
	verify.call_deferred()

# An assertion stops its check, which then returns no value.
func verify():
	var results := [check_rules(),check_records(),check_motion(),check_read_only(),await check_replay(),await check_catch_up(),await check_panels(),await check_rejoin(),await check_large_snapshot(),await check_dropped()]
	if results.all(func(r): return r==true):
		print("PASS spectator")
		quit()
	else:
		print("FAIL spectator ",results)
		quit(1)
