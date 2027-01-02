extends SceneTree

const Link = preload("res://src/infra/network/link.gd")
const Driver = preload("res://src/infra/network/driver.gd")
const Frames = preload("res://tests/social_wire.gd")

class Peer:
	var status := StreamPeerTCP.STATUS_NONE
	var closed := 0
	var opened := 0
	var sent := []
	var bytes := PackedByteArray()
	var reject := false
	var fail_read := false
	var capacity := 999999

	func connect_to_host(host:String,port:int) -> Error:
		assert(host=="127.0.0.1" and port==12345)
		opened += 1
		status = StreamPeerTCP.STATUS_CONNECTING
		return OK

	func poll() -> Error:
		return OK

	func get_status() -> int:
		return status

	func disconnect_from_host():
		closed += 1
		status = StreamPeerTCP.STATUS_NONE

	func get_available_bytes() -> int:
		return bytes.size()

	func get_data(count:int) -> Array:
		assert(count==bytes.size())
		var data := bytes
		bytes = PackedByteArray()
		return [FAILED if fail_read else OK,data]

	func put_partial_data(data:PackedByteArray) -> Array:
		var count := mini(capacity,data.size())
		capacity -= count
		if count>0:
			sent.append(data.slice(0,count))
		return [FAILED if reject else OK,count]

func fresh() -> Link:
	var link := Link.new()
	link.peer = Peer.new()
	assert(link.open(12345,100) and link.poll(101))
	link.peer.status = StreamPeerTCP.STATUS_CONNECTED
	assert(link.poll(110) and link.state==Link.State.OPEN)
	return link

func lifecycle():
	var sent := Link.total_sent
	var received := Link.total_received
	var link := Link.new()
	link.peer = Peer.new()
	var packet := PackedByteArray([9,4])
	var abandoned := Link.new()
	abandoned.peer = Peer.new()
	assert(abandoned.write(packet)!=OK)
	abandoned.close()
	assert(not abandoned.open(12345,1) and abandoned.peer.opened==0 and not abandoned.peer.sent)
	assert(link.write(packet)!=OK and packet==PackedByteArray([9,4]))
	assert(not link.open(-1,0) and not link.open(65536,0))
	link.close()
	assert(not link.open(12345,0) and link.peer.opened==0)
	link = Link.new()
	link.peer = Peer.new()
	assert(link.open(12345,100))
	link.peer.status = StreamPeerTCP.STATUS_NONE
	assert(not link.poll(101) and not link.poll(102))
	assert(link.reason=="connect" and link.peer.closed==1)
	link = fresh()
	assert(not link.open(12345,200) and link.peer.opened==1)
	assert(link.poll(15099) and not link.poll(15100))
	link.close()
	assert(link.reason=="connect" and link.peer.closed==1)
	link = fresh()
	link.peer.bytes = PackedByteArray([8])
	assert(link.poll(15099) and link.read()==PackedByteArray([8]))
	assert(link.poll(99000) and link.deadline==-1)
	link.peer.reject = true
	assert(link.write(packet)!=OK and link.reason=="send" and link.peer.closed==1)
	assert(link.write(packet)!=OK and link.peer.sent.size()==1)
	link = fresh()
	link.peer.bytes = packet
	link.peer.fail_read = true
	assert(link.read().is_empty() and link.reason=="receive")
	assert(Link.total_sent==sent+packet.size() and Link.total_received==received+1)
	link = fresh()
	assert(link.last_send_ms==0 and link.remote=="127.0.0.1:12345")
	assert(link.write(packet)==OK and Link.total_sent==sent+2*packet.size())
	assert(link.last_send_ms>0)
	link.close()

func stalled_native():
	var link := fresh()
	var start := Link.total_sent
	var first := PackedByteArray([1,2,3])
	var second := PackedByteArray([4,5])
	link.peer.capacity = 1
	assert(link.write(first)==OK and link.write(second)==OK)
	first.fill(0)
	second.fill(0)
	assert(link.peer.sent==[PackedByteArray([1])] and link.last_send_ms>0)
	assert(link.poll(100))
	link.peer.capacity = 4
	assert(link.poll(150))
	assert(link.peer.sent==[PackedByteArray([1]),PackedByteArray([2,3]),PackedByteArray([4,5])])
	assert(Link.total_sent==start+5)
	assert(link.write(second)==OK)
	link.peer.reject = true
	assert(not link.poll(200) and link.reason=="send" and link.peer.closed==1)

func end_of_stream():
	var first := fresh()
	var second := fresh()
	var command := Driver.Wire.encode(106,"1",42)
	preload("res://tests/social_wire.gd").mask_range(command,0,command.size(),Driver.Wire.MASK)
	var expected := command.duplicate()
	for i in expected.size():
		expected[i] ^= 0x5a
	preload("res://tests/social_wire.gd").mask_range(command,0,command.size(),0x5a)
	assert(first.write(command)==OK and command==expected)
	command.fill(0)
	assert(first.peer.sent==[expected])
	first.peer.status = StreamPeerTCP.STATUS_NONE
	assert(not first.poll(111) and first.reason=="eof" and first.peer.closed==1)
	assert(not first.open(12345,120) and first.write(expected)!=OK)
	assert(first.peer.sent.size()==1 and not second.peer.sent)
	second.close()

func stop_dispatch_on_transfer():
	# FramingTests.HandlerRejectionStopsCoalescedDispatch. In the client the
	# coordinator stops consuming the old connection when a handoff starts.
	var driver := Driver.new()
	driver.active = true
	driver.settings = {"game_port":1111}
	driver.role_id = 9
	const SwitchCases = preload("res://tests/server_switch.gd")
	driver.settings.cross_forwards = {SwitchCases.KEY:2222}
	assert(driver.route.receive(SwitchCases.transfer(driver),9,driver.settings))
	driver.route.pending = false
	driver.resume_state = {"ticket":"test","user":"test","adult":"1"}
	var home := Frames.frame(14000,PackedByteArray([32,1]))
	var notice := Frames.frame(50002,"old")
	driver.ingest(home+notice)
	assert(driver.route.pending and driver.route.target.is_empty())
	assert(driver.tips.is_empty())
	driver.ingest(notice)
	assert(driver.tips.is_empty())
	driver.route.pending = false
	driver.ingest(Frames.frame(50002,"new"))
	assert(driver.tips==["new"])
	driver.free()

func dispatch():
	stop_dispatch_on_transfer()
	var driver := Driver.new()
	driver.socket = fresh()
	var packet := Driver.Wire.encode(106,"1",42)
	var copy := packet.duplicate()
	assert(driver.write_frame(packet)==OK and packet==copy)
	packet.fill(0)
	var sent:PackedByteArray = driver.socket.peer.sent[0]
	assert(sent==copy)
	preload("res://tests/social_wire.gd").mask_range(sent,0,sent.size(),Driver.Wire.MASK)
	assert(sent.decode_u16(4)==106 and sent.decode_u32(7)==42 and sent[11]==49)
	var joined := Frames.frame(100,"1:ok:0")+Frames.frame(106,"1")
	assert(driver.parser.feed(joined.slice(0,3)).is_empty())
	var parsed := driver.parser.feed(joined.slice(3))
	assert(parsed.size()==2 and parsed[0][0]==100 and parsed[1][0]==106)
	for code in [20,100,101,106]:
		var text := "a::Thử:"
		var reply:PackedByteArray = driver.ingest(Frames.frame(code,text),code)
		assert(reply.get_string_from_utf8().split(":")==PackedStringArray(["a","","Thử",""]))
	assert(driver.ingest(Frames.frame(20,"bad"),20)==null)
	driver.active = true
	driver.timing.waiting = 4
	assert(driver.ingest(Frames.frame(32000,"unknown"))==null)
	assert(driver.timing.waiting==4)
	assert(driver.ingest(Frames.frame(32000,"unknown"),32000)==null)
	assert(driver.ingest(Frames.frame(1,"bad"),1)==null and driver.timing.waiting==4)
	assert(driver.ingest(Frames.frame(32000,"unknown")+Frames.frame(106,"1"),106)=="1".to_utf8_buffer())
	assert(driver.timing.waiting==0)
	# A notification uses raw UTF-8 bytes, including any leading U+FEFF.
	var message := "\uFEFFThử::🌱:"
	driver.ingest(Frames.frame(50002,message))
	assert(driver.tips==[message])
	driver.active = false
	driver.timing.half_trip = -1
	driver.ingest(Frames.frame(107,"1"),107)
	assert(driver.timing.half_trip==-1)
	driver.timing.sent(112,Time.get_ticks_msec()-100)
	driver.ingest(Frames.frame(112,"1"),112)
	assert(driver.timing.half_trip>=50)
	var data := PackedByteArray([1,2,3,255])
	var frame := Frames.frame(104,data)
	var copied:PackedByteArray = driver.ingest(frame,104)
	frame.fill(0)
	assert(copied==data)
	# A malformed frame terminates the batch, even when a complete
	# matching reply follows it in the same read.
	var invalid := PackedByteArray([255,255,255,127,100,0])
	assert(driver.ingest(invalid+Frames.frame(106,"1"),106)==null)
	assert(driver.socket.reason=="receive" and driver.socket.peer.closed==1)
	assert(driver.ingest(Frames.frame(106,"1"),106)==null)
	assert(driver.socket.peer.closed==1)
	driver.free()

class Pending extends Driver:
	var fake
	# This case drives the socket by hand.
	func new_link() -> Link:
		var link := Link.new()
		link.peer = fake
		return link
	func connect_qa() -> bool:
		return await connect_local(12345)

var stale_rejected := false

func sign_in(driver:Pending):
	stale_rejected = not await driver.open_server({"uid":"9","account":"example","mode":"0","timestamp":1,"ticket":"mock"})

func replaced():
	var driver := Pending.new()
	root.add_child(driver)
	driver.set_process(false)
	var peer := Peer.new()
	driver.fake = peer
	sign_in(driver)
	assert(peer.opened==1 and peer.sent.is_empty())
	peer.status = StreamPeerTCP.STATUS_CONNECTED
	await process_frame
	assert(peer.sent.size()==1)
	peer.bytes = Frames.frame(20,"9:example:mock:0")
	driver.socket.close()
	driver.socket = fresh()
	await process_frame
	assert(stale_rejected and peer.closed==1 and not peer.bytes.is_empty())
	assert(driver.socket.state==Link.State.OPEN and driver.socket.peer.sent.is_empty())
	driver.free()

func _initialize():
	verify.call_deferred()

func versions():
	var driver := Driver.new()
	root.add_child(driver)
	driver.set_process(false)
	driver.socket = fresh()
	driver.role_id = 23
	var peer:Peer = driver.socket.peer
	driver.release.configure(1,"v3")
	# A version echo and time sync may arrive in the same read.
	peer.bytes = Frames.frame(675,"1:3")+Frames.frame(105,"23:42")
	var reply := await driver.request(105,"23:42")
	assert(reply.get_string_from_utf8()=="23:42" and peer.sent.size()==2)
	var captured := {"frames":peer.sent,"Wire":Driver.Wire}
	assert(Frames.sent(captured)==[105,"23:42"])
	assert(Frames.sent(captured)==[675,"23:-1:1:3"])
	assert(not driver.release.take_warning())
	for phase in [false,true]:
		driver.active = phase
		for invalid in ["","1","1:2","0:2:1","1:2:3:4","other:1:0"]:
			driver.ingest(Frames.frame(675,invalid))
			assert(not driver.release.take_warning())
		driver.ingest(Frames.frame(675,"1:2:5"))
		assert(driver.release.take_warning()==driver.release.OUTDATED)
		assert(not driver.release.take_warning())
	driver.release.configure(4,"fixture")
	assert(driver.release.report(3)=="3:-1:4:0")
	driver.ingest(Frames.frame(675,"1:2:5"))
	driver.drop()
	assert(not driver.release.take_warning())
	driver.free()

func lobby_heartbeat():
	for role in [0,12]:
		var driver := Driver.new()
		driver.socket = fresh()
		var peer:Peer = driver.socket.peer
		driver.role_id = role
		driver.gate.waiting = role>0
		driver.pulse.token = 64
		# Start one period back, so the first heartbeat is due now.
		driver.gate.start(Time.get_ticks_msec()-driver.gate.PERIOD)
		var before := Time.get_ticks_msec()
		assert(driver.check_role_connection())
		assert(driver.timing.started.get(23,-1)>=before and peer.sent.size()==1)
		var packet:PackedByteArray = peer.sent[0].duplicate()
		preload("res://tests/social_wire.gd").mask_range(packet,0,packet.size(),Driver.Wire.MASK)
		assert(packet.decode_u16(4)==23)
		var fields = Driver.Proto.decode("scclient_heart",packet.slice(11),[1,2,4])
		assert(fields[1]==(role if role else -1) and fields[2]==64 and fields[4]>0)
		peer.bytes = Frames.frame(23,"")
		driver.timing.half_trip = -1
		assert(driver.check_role_connection() and driver.timing.half_trip>=0)
		assert(driver.gate.received>=before)
		assert(driver.timing.half_trip<=(Time.get_ticks_msec()-before)/2)
		driver.timing.started.clear()
		driver.gate.start(Time.get_ticks_msec()-driver.gate.PERIOD)
		peer.reject = true
		assert(not driver.check_role_connection() and not driver.timing.started.has(23))
		driver.free()

func loopback():
	var server := TCPServer.new()
	assert(server.listen(0,"127.0.0.1")==OK)
	var link := Link.new()
	assert(link.open(server.get_local_port(),Time.get_ticks_msec()))
	var deadline := Time.get_ticks_msec()+2000
	while not server.is_connection_available() or link.state!=Link.State.OPEN:
		assert(link.poll(Time.get_ticks_msec()) and Time.get_ticks_msec()<deadline)
		await process_frame
	var other := server.take_connection()
	server.stop()
	var command := Frames.frame(106,"123")
	assert(link.write(command)==OK)
	while other.get_available_bytes()<command.size():
		assert(link.poll(Time.get_ticks_msec()) and Time.get_ticks_msec()<deadline)
		await process_frame
	assert(other.get_data(command.size())==[OK,command])
	assert(other.put_data(command.slice(0,1))==OK)
	while link.deadline>=0:
		assert(link.poll(Time.get_ticks_msec()) and Time.get_ticks_msec()<deadline)
		await process_frame
	var parser := Driver.Wire.new()
	assert(parser.feed(link.read()).is_empty())
	assert(other.put_data(command.slice(1)+command)==OK)
	other.disconnect_from_host()
	var packets := []
	while link.poll(Time.get_ticks_msec()):
		packets.append_array(parser.feed(link.read()))
		assert(Time.get_ticks_msec()<deadline)
		await process_frame
	assert(link.reason=="eof" and packets.size()==2)
	for packet in packets:
		assert(packet[0]==106 and packet[1]=="123".to_utf8_buffer())

func verify_table(path:String):
	var accepted := {}
	var payload := "\uFEFFThử::🌱:".to_utf8_buffer()
	var driver := Driver.new()
	var parser := Driver.Wire.new()
	for row in JSON.parse_string(FileAccess.get_file_as_string(path)):
		var id := int(row.id)
		accepted[id] = true
		var packet := Frames.frame(id,payload)
		# Another packet starts immediately after the declared payload.
		packet.append_array(Frames.frame(32000,"ignored"))
		var body:PackedByteArray
		# Version and server changes are intercepted before a pending
		# request. Compare their envelopes without acting on the fixtures.
		if id in [driver.release.COMMAND,Driver.ServerSwitch.COMMAND]:
			var frames := parser.feed(packet)
			assert(frames.size()==2 and frames[0][0]==id)
			body = frames[0][1]
		else:
			body = driver.ingest(packet,id)
		packet.fill(0)
		if row.fields==null:
			assert(body==Marshalls.base64_to_raw(row.body),"binary ID %d"%id)
		else:
			assert(Driver.Wire.text(body).split(":")==PackedStringArray(row.fields),"text ID %d"%id)
	driver.free()
	# Gói riêng của server dự án, client desktop không có.
	var extensions := [50079,50155]
	assert(accepted.size()==971 and not extensions.any(func(id): return accepted.has(id)))
	for id in 65536:
		assert(Driver.Wire.accepts(id,payload)==(id in extensions or accepted.has(id)),"inbound ID %s"%id)
	print("PASS all 65536 inbound IDs")

func verify():
	var args := OS.get_cmdline_user_args()
	if args.size()==2 and args[0]=="--dispatch-table":
		verify_table(args[1])
	await loopback()
	stalled_native()
	end_of_stream()
	lobby_heartbeat()
	await versions()
	lifecycle()
	dispatch()
	await replaced()
	var driver := Driver.new()
	root.add_child(driver)
	driver.set_process(false)
	driver.socket = fresh()
	var peer:Peer = driver.socket.peer
	peer.bytes = Frames.frame(20,"bad")+Frames.frame(20,"1:ok:2:3")
	var reply := await driver.request(20,"fixture")
	assert(reply.get_string_from_utf8()=="1:ok:2:3" and peer.sent.size()==1)
	driver.active = true
	driver.role_id = 9
	driver.resume_state = {"user":"demo","ticket":"mock","adult":"0"}
	driver.pulse.token = 11
	peer.status = StreamPeerTCP.STATUS_NONE
	driver._process(0)
	driver._process(0)
	assert(not driver.active and driver.resume_state.role==9 and driver.resume_state.token==11)
	assert(peer.closed==1 and peer.opened==1 and peer.sent.size()==1)
	driver.free()
	print("PASS connection lifecycle, framing, dispatch and interruption")
	quit()
