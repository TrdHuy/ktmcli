extends SceneTree

const Link = preload("res://src/infra/network/driver/link.gd")
const Gateway = preload("res://src/infra/network/driver/browser_link.gd")


func _initialize():
	if not ClassDB.class_exists(&"KtmTransport"):
		push_error("missing KtmTransport")
		quit(1)
		return
	run.call_deferred()


func compare_timing():
	const Timing = preload("res://src/infra/network/driver/timing.gd")
	const Pulse = preload("res://src/infra/network/driver/pulse.gd")
	const Proto = preload("res://src/infra/network/driver/proto.gd")
	var timer = ClassDB.instantiate(&"KtmTiming")
	var reference := Timing.new()
	timer.enter(0)
	reference.enter(0)
	for now in range(0, 124000, 200):
		for command in [23, 112]:
			assert(timer.due(command, now) == reference.due(command, now))
		assert(timer.sample(9, now, now + 17) == reference.sample(9, now, now + 17))
		if now in [14600, 28200, 74000]:
			timer.received(613, now)
			reference.received(613, now)
		if now == 30000:
			timer.sent(112, now - 137)
			reference.sent(112, now - 137)
			timer.received(112, now)
			reference.received(112, now)
		assert(timer.label(now) == reference.label(now))
		assert(timer.expired(false) == reference.expired(false))
		assert(timer.expired(true) == reference.expired(true))
		assert(timer.clock_request(9, now) == reference.clock_request(9, now))
		assert(timer.status().half_trip == reference.half_trip)
		assert(timer.status().waiting == reference.waiting)
		assert(timer.status().samples == reference.samples)
	for reply in ["9:98000000:95000000", "5:98000000:95000000", "9", "9:abc:1", "9:1:abc", "9:1:2:3"]:
		timer.clock_reply(9, reply, 100000000)
		reference.clock_reply(9, reply.to_utf8_buffer(), 100000000)
		assert(timer.status().offset == reference.local_minus_server)
	for initial in [true, false]:
		timer.sync_reply(9, "9:80000000:89000000", 100000000, initial)
		reference.sync_reply(9, "9:80000000:89000000", 100000000, initial)
		assert(timer.status().offset == reference.local_minus_server)
		assert(timer.verification_stamp(63082281601234) == reference.verification_stamp(63082281601234))
	var pulse := Pulse.new()
	for code in ["invalid", "-1", "-2", "-3", "-10", "-100", "-11006", "-9", "0", "87"]:
		var response = timer.sign_in(code)
		assert((response != null and response >= 0) == pulse.sign_in(code).is_empty())
		for instant in [100,60099,60100]:
			assert(timer.heartbeat(9,instant) == pulse.due(9,instant))
	for role in [8,9]:
		var packet := Proto.encode("scclient_heart",{1:role,3:120})
		timer.sync_heartbeat(9, packet, 100)
		pulse.sync(9, packet, 100)
		assert(timer.status().delta == pulse.delta)
	print("PASS core ping, heartbeat and clock offsets")


func compare_requests():
	const Queue = preload("res://src/infra/network/driver/request_queue.gd")
	const Http = preload("res://src/infra/network/driver/http_task.gd")
	const Channel = preload("res://src/infra/network/channel.gd")
	var bridge = ClassDB.instantiate(&"KtmRequests")
	var queue := Queue.new()
	for item in [["", Queue.Mode.GET, 0, null, 0, null],
			["a", Queue.Mode.GET_PROGRESS, 1, 11, 3, null],
			["a", Queue.Mode.GET_PROGRESS, 2, 12, 9, null],
			["a", Queue.Mode.BINARY, 3, 13, 1, PackedByteArray([1])],
			["b", Queue.Mode.GET_WITH_DATA, 4, 14, 1, null],
			["c", Queue.Mode.FORM, 5, null, 2, {"data":1}],
			["d", Queue.Mode.BINARY, 6, 17, 1, PackedByteArray([4])]]:
		queue.enqueue(item[0], item[1], item[2], item[3], item[4], item[5])
		bridge.enqueue(item[0], item[1], item[2], item[3], item[4], item[5])
	assert(bridge.dispatch(10) == queue.dispatch(10))
	for entry in [[13, {1:{"progress":0.25}}], [14,{1:{"done":true,"status":404}}], [40,{}], [40.01,{}]]:
		assert(bridge.update(entry[0],entry[1]) == queue.update(entry[0],entry[1]))
	for path in ["VerifyAccount.aspx","LoginSDK.aspx","GetServerList.aspx","RegisterSDK.aspx","ChangePasswordSDK.aspx","other"]:
		for kind in [Http.RAW, Http.FORM, "other"]:
			assert(bridge.sdk_seconds(path,kind) == Http.sdk_seconds(path,kind))
	for result in [HTTPRequest.RESULT_SUCCESS, HTTPRequest.RESULT_TIMEOUT, HTTPRequest.RESULT_CANT_CONNECT]:
		for status in [199,200,299,300,404]:
			var body := PackedByteArray([23,45])
			assert(bridge.response(result,status,body) == Http.response(result,status,body))
	var channel := Channel.new()
	var payload := {"op":"chào", "n":1}
	var packet := Channel.wrap(payload)
	assert(bridge.wrap(payload) == packet)
	for part in [packet.slice(0,3), packet.slice(3) + packet, "020000005b5d".hex_decode(), packet]:
		assert(bridge.consume(part) == channel.consume(part))
		assert(bridge.rejected() == channel.rejected)
	print("PASS core request scheduling, HTTP policy and local channel")


func run():
	if not ClassDB.class_exists(&"KtmRequests"):
		push_error("missing KtmRequests")
		quit(1)
		return
	compare_requests()
	if not ClassDB.class_exists(&"KtmTiming"):
		push_error("missing KtmTiming")
		quit(1)
		return
	compare_timing()
	await exercise(false)
	await exercise(true)
	print("PASS core TCP and WebSocket loopback")
	quit()


func exercise(web: bool):
	var listener := TCPServer.new()
	assert(listener.listen(0, "127.0.0.1") == OK)
	var port := listener.get_local_port()
	var link = ClassDB.instantiate(&"KtmTransport")
	var server := WebSocketPeer.new()
	var peer: StreamPeerTCP
	var route := "ws://127.0.0.1:%d/" % port
	if web:
		server.supported_protocols = PackedStringArray(["ktm"])
		server.outbound_buffer_size = Gateway.LIMIT
		assert(not link.configure(port, "ws://127.0.0.1:0/", ""))
		assert(not link.configure(port, "ws://127.0.0.1:5@example.invalid/", ""))
		assert(link.configure(port, route, "local-test"))
		assert(not link.open(port + 1, 0))
	assert(link.write(PackedByteArray([1]), 0) == ERR_UNCONFIGURED)
	assert(not link.open(0, 0))
	assert(link.open(port, 10) and not link.open(port, 10))
	assert(link.status().remote == "127.0.0.1:%d" % port and link.status().deadline == 15010)
	for i in 250:
		assert(link.poll(10 + i))
		if peer == null and listener.is_connection_available():
			peer = listener.take_connection()
			if web:
				assert(server.accept_stream(peer) == OK)
		if web:
			server.poll()
		if peer != null and link.status().state == Link.State.OPEN:
			break
		await process_frame
	assert(peer != null and link.status().state == Link.State.OPEN)
	if web:
		assert(server.get_selected_protocol() == "ktm")
	assert(link.write(PackedByteArray(), 101) == ERR_INVALID_DATA)
	var sample := PackedByteArray([0, 255, 3])
	assert(link.write(sample, 122) == OK)
	assert(link.status().last_send_ms == 122 and link.status().sent == 3)
	for i in 250:
		assert(link.poll(500 + i))
		if web:
			server.poll()
			if server.get_available_packet_count():
				break
		else:
			peer.poll()
			if peer.get_available_bytes() >= 3:
				break
		await process_frame
	if web:
		assert(server.get_packet() == sample and not server.was_string_packet())
	else:
		assert(peer.get_data(3) == [OK, sample])
	var payload := PackedByteArray()
	payload.resize(Gateway.SLICE * Gateway.BUDGET + 5 if web else 6)
	payload[-1] = 87
	if web:
		assert(server.put_packet(payload) == OK)
	else:
		assert(peer.put_data(payload) == OK)
	var received := PackedByteArray()
	for i in 250:
		if web:
			server.poll()
		assert(link.poll(1000 + i))
		received.append_array(link.read())
		if not received.is_empty():
			break
		await process_frame
	if web:
		assert(received.size() == Gateway.SLICE * Gateway.BUDGET)
	assert(link.poll(18000) and link.status().deadline == -1)
	received.append_array(link.read())
	assert(received == payload and link.status().received == payload.size())
	if web:
		assert(server.send_text("invalid") == OK)
		for i in 120:
			server.poll()
			if not link.poll(20000 + i):
				break
			await process_frame
		assert(link.status().reason == "receive")
		server.close(-1)
	else:
		peer.disconnect_from_host()
		for i in 120:
			if not link.poll(20000 + i):
				break
			await process_frame
		assert(link.status().reason == "eof")
	assert(not link.open(port, 0) and link.read().is_empty())
	var silent = ClassDB.instantiate(&"KtmTransport")
	if web:
		assert(silent.configure(port, route, ""))
	assert(silent.open(port, 20) and silent.poll(15019) and not silent.poll(15020))
	assert(silent.status().reason == "connect")
	listener.stop()
