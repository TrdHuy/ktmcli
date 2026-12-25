extends Node
const Channel = preload("res://infra/network/channel.gd")

func exchange() -> bool:
	var endpoint := StreamPeerTCP.new()
	var inbox := Channel.new()
	var route := ["hello","roster","enter"]
	var cursor_step := 0
	if endpoint.connect_to_host("127.0.0.1",28761) != OK:
		return false
	var deadline := Time.get_ticks_msec()+5000
	var waiting := false
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		endpoint.poll()
		if endpoint.get_status() == StreamPeerTCP.STATUS_CONNECTING:
			continue
		if endpoint.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		if not waiting:
			if endpoint.put_data(Channel.wrap({"op":route[cursor_step]})) != OK:
				break
			waiting = true
		var available := endpoint.get_available_bytes()
		if available == 0:
			continue
		var incoming := endpoint.get_data(available)
		if incoming[0] != OK:
			break
		for reply in inbox.consume(incoming[1]):
			if reply.get("ack") != route[cursor_step] or reply.get("ok") != true:
				return false
			cursor_step += 1
			waiting = false
			if cursor_step == route.size():
				print("PASS local handshake, roster and zone entry")
				return true
	return false
