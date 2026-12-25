extends "res://infra/network/driver/link.gd"

# Each QA game port has its own browser gateway. The route is supplied by
# the host page, never by a server packet. Tickets stay in memory.
const LIMIT := 1048576
const SLICE := 16384
const BUDGET := 16
var channel = WebSocketPeer.new()
var queue:Array[PackedByteArray] = []
var queued_bytes := 0
var offset := 0
var batch := PackedByteArray()
var terminal := ""
var close_after_read := false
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

func open(port:int,now:int,_host:="") -> bool:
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

func draining() -> bool:
	return state!=State.CLOSED and not terminal.is_empty()

func collect():
	# WebSocketPeer on Web may admit several messages past its configured
	# buffer size. Count unread bytes, including a partially consumed message.
	for i in channel.get_available_packet_count():
		var packet:PackedByteArray = channel.get_packet()
		if channel.get_packet_error()!=OK or channel.was_string_packet() or packet.size()>LIMIT-queued_bytes:
			terminal = "receive"
			channel.close(-1)
			return
		if not packet.is_empty():
			queue.append(packet)
			queued_bytes += packet.size()

func poll(now:int) -> bool:
	if state not in [State.OPENING,State.OPEN]:
		return false
	if terminal.is_empty():
		channel.poll()
		var status:int = channel.get_ready_state()
		if status==WebSocketPeer.STATE_OPEN:
			state = State.OPEN
		collect()
		if terminal.is_empty() and status>=WebSocketPeer.STATE_CLOSING:
			terminal = "connect" if state==State.OPENING else "eof"
	if not batch.is_empty():
		return true
	var slices := 0
	while slices<BUDGET and not queue.is_empty():
		var packet:PackedByteArray = queue[0]
		var end := mini(offset+SLICE,packet.size())
		batch.append_array(packet.slice(offset,end))
		total_received += end-offset
		queued_bytes -= end-offset
		offset = end
		if offset==packet.size():
			queue.pop_front()
			offset = 0
		slices += 1
	# Unity observes EOF only if it still has budget for a zero-byte read.
	close_after_read = draining() and slices<BUDGET
	if not batch.is_empty():
		deadline = -1
	elif close_after_read:
		close(terminal)
		return false
	elif deadline>=0 and now>=deadline:
		close("connect")
		return false
	return true

func read() -> PackedByteArray:
	var result := batch
	batch = PackedByteArray()
	if close_after_read:
		close(terminal)
	return result

func write(bytes:PackedByteArray) -> Error:
	if state!=State.OPEN or draining():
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
	reason = terminal if terminal else cause
	deadline = -1
	if terminal!="receive":
		channel.close(-1)
	queue.clear()
	queued_bytes = 0
	batch = PackedByteArray()
	offset = 0
	close_after_read = false
