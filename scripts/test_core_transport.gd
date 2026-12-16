extends SceneTree

const Link = preload("res://infra/network/driver/link.gd")
const Gateway = preload("res://infra/network/driver/browser_link.gd")


func _initialize():
	if not ClassDB.class_exists(&"KtmTransport"):
		push_error("missing KtmTransport")
		quit(1)
		return
	run.call_deferred()


func run():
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
