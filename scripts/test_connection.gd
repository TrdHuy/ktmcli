extends SceneTree

const Link = preload("res://infra/network/driver/link.gd")
const Driver = preload("res://infra/network/driver/session.gd")
const Frames = preload("res://tests/social_wire.gd")

class Peer:
	var status := StreamPeerTCP.STATUS_NONE
	var closed := 0
	var opened := 0
	var sent := []
	var bytes := PackedByteArray()
	var reject := false
	var fail_read := false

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

	func put_data(data:PackedByteArray) -> Error:
		sent.append(data.duplicate())
		return FAILED if reject else OK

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

func end_of_stream():
	var first := fresh()
	var second := fresh()
	var command := Driver.Wire.encode(106,"1",42)
	Driver.Wire.mask_range(command,0,command.size(),Driver.Wire.MASK)
	var expected := command.duplicate()
	for i in expected.size():
		expected[i] ^= 0x5a
	Driver.Wire.mask_range(command,0,command.size(),0x5a)
	assert(first.write(command)==OK and command==expected)
	command.fill(0)
	assert(first.peer.sent==[expected])
	first.peer.status = StreamPeerTCP.STATUS_NONE
	assert(not first.poll(111) and first.reason=="eof" and first.peer.closed==1)
	assert(not first.open(12345,120) and first.write(expected)!=OK)
	assert(first.peer.sent.size()==1 and not second.peer.sent)
	second.close()

func dispatch():
	var driver := Driver.new()
	driver.socket = fresh()
	var packet := Driver.Wire.encode(106,"1",42)
	var copy := packet.duplicate()
	assert(driver.write_frame(packet)==OK and packet==copy)
	packet.fill(0)
	var sent:PackedByteArray = driver.socket.peer.sent[0]
	assert(sent==copy)
	Driver.Wire.mask_range(sent,0,sent.size(),Driver.Wire.MASK)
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
	assert(driver.ingest(Frames.frame(32000,"unknown"))==null)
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
	driver.socket.peer = peer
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
		driver.gate.start(Time.get_ticks_msec())
		driver.gate.next_check = 0
		var before := Time.get_ticks_msec()
		assert(driver.check_role_connection())
		assert(driver.timing.started.get(23,-1)>=before and peer.sent.size()==1)
		var packet:PackedByteArray = peer.sent[0].duplicate()
		Driver.Wire.mask_range(packet,0,packet.size(),Driver.Wire.MASK)
		assert(packet.decode_u16(4)==23)
		var fields = Driver.Proto.decode("scclient_heart",packet.slice(11),[1,2,4])
		assert(fields[1]==(role if role else -1) and fields[2]==64 and fields[4]>0)
		peer.bytes = Frames.frame(23,"")
		driver.timing.half_trip = -1
		assert(driver.check_role_connection() and driver.timing.half_trip>=0)
		assert(driver.timing.half_trip<=(Time.get_ticks_msec()-before)/2)
		driver.timing.started.clear()
		driver.gate.next_check = 0
		peer.reject = true
		assert(not driver.check_role_connection() and not driver.timing.started.has(23))
		driver.free()

func verify():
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
