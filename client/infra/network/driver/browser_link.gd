extends "res://infra/network/driver/link.gd"

# Each QA game port has its own browser gateway. The route is supplied by
# the host page, never by a server packet. Tickets stay in memory.
const LIMIT := 1048576
const SLICE := 16384
const BUDGET := 16
var channel = WebSocketPeer.new()
var pending := PackedByteArray()
var offset := 0
var batch := PackedByteArray()
var receive_failed := false
var endpoint := ""
var game_port := 0

func configure(port:int,routes,tickets) -> bool:
	if state!=State.NEW or game_port or routes==null or port<1 or port>65535:
		return false
	var key := "127.0.0.1:%d"%port
	var url = routes.get(key) if routes is Dictionary else routes[key]
	if not url is String:
		return false
	var parts:PackedStringArray = url.split("/",true,3)
	if parts.size()<3 or parts[0] not in ["ws:","wss:"] or not parts[1].is_empty():
		return false
	var address := parts[2].split(":")
	if address.size()!=2 or address[0]!="127.0.0.1" or not address[1].is_valid_int():
		return false
	var gateway := int(address[1])
	if str(gateway)!=address[1] or gateway<1 or gateway>65535:
		return false
	if tickets!=null:
		var ticket = tickets.get(key) if tickets is Dictionary else tickets[key]
		if ticket!=null and not ticket is String:
			return false
		if ticket:
			channel.supported_protocols = PackedStringArray(["ktm",ticket])
	game_port = port
	endpoint = url
	return true

func open(port:int,now:int) -> bool:
	if state!=State.NEW or port!=game_port or endpoint.is_empty():
		return false
	remote = "127.0.0.1:%d"%port
	state = State.OPENING
	deadline = now+FIRST_BYTE_MS
	channel.inbound_buffer_size = LIMIT
	channel.outbound_buffer_size = LIMIT
	if channel.connect_to_url(endpoint)!=OK:
		close("connect")
		return false
	return true

func poll(now:int) -> bool:
	if state not in [State.OPENING,State.OPEN]:
		return false
	if receive_failed:
		# Deliver valid bytes exactly once before surfacing the terminal error.
		if not batch.is_empty():
			return true
		close("receive")
		return false
	channel.poll()
	var status:int = channel.get_ready_state()
	if status==WebSocketPeer.STATE_OPEN:
		state = State.OPEN
	if batch.is_empty():
		var queued:int = channel.get_available_packet_count()
		var slices := 0
		while slices<BUDGET:
			if offset>=pending.size():
				if queued==0:
					break
				queued -= 1
				pending = channel.get_packet()
				offset = 0
				if channel.get_packet_error()!=OK or channel.was_string_packet() or pending.size()>LIMIT:
					if batch.is_empty():
						close("receive")
						return false
					receive_failed = true
					channel.close(-1)
					pending = PackedByteArray()
					break
				# The original JS queue never enqueues empty binary messages.
				if pending.is_empty():
					continue
			slices += 1
			var end := mini(offset+SLICE,pending.size())
			batch.append_array(pending.slice(offset,end))
			total_received += end-offset
			offset = end
	if not batch.is_empty():
		deadline = -1
	elif status>=WebSocketPeer.STATE_CLOSING:
		close("connect" if state==State.OPENING else "eof")
		return false
	elif deadline>=0 and now>=deadline:
		close("connect")
		return false
	return true

func read() -> PackedByteArray:
	var result := batch
	batch = PackedByteArray()
	if offset>=pending.size():
		pending = PackedByteArray()
		offset = 0
	return result

func write(bytes:PackedByteArray) -> Error:
	if state!=State.OPEN or receive_failed:
		return ERR_UNCONFIGURED
	if bytes.is_empty():
		return ERR_INVALID_DATA
	if channel.get_current_outbound_buffered_amount()+bytes.size()>LIMIT:
		close("send")
		return ERR_OUT_OF_MEMORY
	var result:Error = channel.put_packet(bytes)
	if result!=OK:
		close("send")
	else:
		total_sent += bytes.size()
		last_send_ms = preload("res://infra/network/driver/timing.gd").wall_time_ms()
	return result

func close(cause:="closed"):
	if state==State.CLOSED:
		return
	state = State.CLOSED
	reason = "receive" if receive_failed else cause
	deadline = -1
	if not receive_failed:
		channel.close(-1)
	pending = PackedByteArray()
	batch = PackedByteArray()
	offset = 0
