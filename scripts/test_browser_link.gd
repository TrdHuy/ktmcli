extends SceneTree

const Gateway = preload("res://src/infra/network/driver/browser_link.gd")
const ROUTE := "127.0.0.1:12345"

class Drain:
	var queued := []
	var is_text := false
	var buffered := 0
	var status := WebSocketPeer.STATE_CLOSING
	var closes := 0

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
	func get_current_outbound_buffered_amount() -> int:
		return buffered
	func put_packet(data:PackedByteArray) -> Error:
		buffered += data.size()
		return OK
	func close(_code:int):
		closes += 1
		status = WebSocketPeer.STATE_CLOSED

func check_limit():
	var sent := Gateway.total_sent
	var received := Gateway.total_received
	var link := Gateway.new()
	link.channel = Drain.new()
	link.state = Gateway.State.OPEN
	for i in 17:
		link.channel.queued.append(PackedByteArray([i]))
	assert(link.poll(0) and link.read()==PackedByteArray(range(16)))
	assert(link.poll(1) and link.read()==PackedByteArray([16]))
	assert(not link.poll(2) and link.reason=="eof")
	assert(Gateway.total_received==received+17)
	link = Gateway.new()
	link.channel = Drain.new()
	link.state = Gateway.State.OPEN
	link.channel.status = WebSocketPeer.STATE_OPEN
	link.channel.buffered = Gateway.LIMIT-1
	assert(link.write(PackedByteArray([1]))==OK)
	var time := link.last_send_ms
	assert(link.write(PackedByteArray([2]))==ERR_OUT_OF_MEMORY)
	assert(time>0 and link.last_send_ms==time and Gateway.total_sent==sent+1)
	assert(link.reason=="send" and link.channel.buffered==Gateway.LIMIT)

func check_empty():
	var link := Gateway.new()
	link.channel = Drain.new()
	link.channel.status = WebSocketPeer.STATE_OPEN
	link.state = Gateway.State.OPEN
	link.deadline = 15000
	for i in Gateway.BUDGET:
		link.channel.queued.append(PackedByteArray())
	link.channel.queued.append(PackedByteArray([23]))
	assert(link.poll(15000) and link.read()==PackedByteArray([23]))
	assert(link.deadline==-1)
	link.close()

func check_prefix():
	var over := PackedByteArray()
	over.resize(Gateway.LIMIT+1)
	for invalid in ["text",over]:
		var link := Gateway.new()
		link.channel = Drain.new()
		link.channel.status = WebSocketPeer.STATE_OPEN
		link.state = Gateway.State.OPEN
		var valid := PackedByteArray([3,0,0,0,106,0,49])
		link.channel.queued = [valid.slice(0,4),valid.slice(4),invalid]
		var before := Gateway.total_received
		assert(link.poll(1) and link.poll(2))
		assert(link.write(valid)!=OK)
		assert(link.read()==valid and link.read().is_empty())
		assert(Gateway.total_received-before==valid.size())
		assert(not link.poll(3) and link.reason=="receive")
		assert(not link.poll(4) and link.channel.status==WebSocketPeer.STATE_CLOSED)
		assert(link.channel.closes==1)

func final_packet(data:PackedByteArray) -> Gateway:
	var link := Gateway.new()
	link.channel = Drain.new()
	link.channel.queued = [data]
	link.state = Gateway.State.OPEN
	return link

func check_final_dispatch():
	const Frames = preload("res://tests/social_wire.gd")
	const Driver = preload("res://src/infra/network/driver/session.gd")
	var driver := Driver.new()
	root.add_child(driver)
	driver.socket = final_packet(Frames.frame(106,"19"))
	assert(await driver.request(106,"19")=="19".to_utf8_buffer())
	assert(driver.socket.reason=="eof")
	driver.socket = final_packet(Frames.frame(675,"1:1:1"))
	driver.gate.start(0)
	assert(not driver.check_role_connection() and driver.release.warning)
	assert(driver.socket.reason=="eof")
	driver.socket = final_packet(Frames.frame(141,"19:11:0:100"))
	driver.active = true
	driver.role_id = 19
	driver.character = {1:19,5:10,9:0}
	driver._process(0)
	assert(not driver.active and driver.character[5]==11)
	assert(driver.socket.reason=="eof" and driver.socket.channel.buffered==0)
	driver.free()

func _initialize():
	verify.call_deferred()

func verify():
	check_limit()
	check_empty()
	check_prefix()
	await check_final_dispatch()
	var link := Gateway.new()
	assert(not link.open(12345,0))
	for invalid in [null,{}, {ROUTE:123}, {ROUTE:"ws://127.0.0.1:0/"},{ROUTE:"ws://127.0.0.1:5@example.invalid/"}]:
		assert(not link.configure(12345,invalid,null))
	var listener := TCPServer.new()
	assert(listener.listen(0,"127.0.0.1")==OK)
	var routes := {ROUTE:"ws://127.0.0.1:%d/game"%listener.get_local_port()}
	assert(link.configure(12345,routes,{ROUTE:"local-test"}))
	assert(not link.open(12346,0))
	assert(link.open(12345,0))
	assert(not link.open(12345,1))
	var server := WebSocketPeer.new()
	server.supported_protocols = PackedStringArray(["ktm"])
	server.outbound_buffer_size = Gateway.LIMIT
	var accepted := false
	for i in 250:
		assert(link.poll(i))
		if not accepted and listener.is_connection_available():
			assert(server.accept_stream(listener.take_connection())==OK)
			accepted = true
		server.poll()
		if server.get_ready_state()==WebSocketPeer.STATE_OPEN and link.state==Gateway.State.OPEN:
			break
		await process_frame
	assert(link.state==Gateway.State.OPEN and server.get_selected_protocol()=="ktm")
	assert(link.write(PackedByteArray([0,255,3]))==OK)
	for i in 150:
		assert(link.poll(1000+i))
		server.poll()
		if server.get_available_packet_count():
			break
		await process_frame
	assert(server.get_packet()==PackedByteArray([0,255,3]) and not server.was_string_packet())
	var bytes := PackedByteArray()
	bytes.resize(Gateway.BUDGET*Gateway.SLICE+5)
	bytes[-1] = 87
	assert(server.put_packet(bytes)==OK)
	var first := PackedByteArray()
	for i in 250:
		server.poll()
		assert(link.poll(2000+i))
		first = link.read()
		if first:
			break
		await process_frame
	assert(first.size()==Gateway.BUDGET*Gateway.SLICE and link.deadline==-1)
	assert(link.poll(18000))
	assert(first+link.read()==bytes)
	assert(server.send_text("wrong format")==OK)
	for i in 120:
		server.poll()
		if not link.poll(20000+i):
			break
		await process_frame
	assert(link.reason=="receive" and link.state==Gateway.State.CLOSED)
	assert(not link.open(12345,25000) and link.read().is_empty())
	server.close(-1)
	var silent := Gateway.new()
	assert(silent.configure(12345,routes,null))
	assert(silent.open(12345,20))
	assert(silent.poll(15019) and not silent.poll(15020))
	assert(silent.state==Gateway.State.CLOSED and silent.reason=="connect")
	listener.stop()
	print("PASS browser gateway, binary transport, receive budget, partial data, timeout and single use")
	quit()
