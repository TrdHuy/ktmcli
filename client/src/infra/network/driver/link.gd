extends RefCounted

# A connection is single-use. The owner creates a fresh one only for an
# explicit new session. A partial frame counts as the first server response.
enum State { NEW, OPENING, OPEN, CLOSED }
const FIRST_BYTE_MS := 15000
# The byte totals span sessions, but the last successful send belongs to one connection.
static var total_sent := 0
static var total_received := 0
var last_send_ms := 0
var remote := ""
var peer = StreamPeerTCP.new()
var state := State.NEW
var deadline := -1
var reason := ""
var unsent:Array[PackedByteArray] = []

# StreamPeerTCP resolves a host name before connecting, like Unity's
# Dns.GetHostAddresses, and accepts IPv4 or IPv6 literals.
func open(port:int,now:int,host:="127.0.0.1") -> bool:
	if state!=State.NEW or port<=0 or port>65535 or host.is_empty():
		return false
	remote = ("[%s]:%d" if ":" in host else "%s:%d")%[host,port]
	state = State.OPENING
	deadline = now+FIRST_BYTE_MS
	if peer.connect_to_host(host,port)!=OK:
		close("connect")
		return false
	return true

func close(cause:="closed"):
	if state==State.CLOSED:
		return
	state = State.CLOSED
	deadline = -1
	reason = cause
	unsent.clear()
	peer.disconnect_from_host()

func poll(now:int) -> bool:
	if state!=State.OPENING and state!=State.OPEN:
		return false
	var error:Error = peer.poll()
	var status:int = peer.get_status()
	if error==OK and status==StreamPeerTCP.STATUS_CONNECTED:
		state = State.OPEN
		if deadline>=0 and peer.get_available_bytes()>0:
			deadline = -1
	elif error!=OK or state==State.OPEN or status!=StreamPeerTCP.STATUS_CONNECTING:
		close("connect" if state==State.OPENING else "eof")
		return false
	if deadline>=0 and now>=deadline:
		close("connect")
		return false
	return unsent.is_empty() or flush_native()==OK

func draining() -> bool:
	return false

func read() -> PackedByteArray:
	if state!=State.OPEN:
		return []
	var size:int = peer.get_available_bytes()
	if size<=0:
		return []
	var result:Array = peer.get_data(size)
	if result[0]!=OK:
		close("receive")
		return []
	deadline = -1
	total_received += result[1].size()
	return result[1]

func write(bytes:PackedByteArray) -> Error:
	if state!=State.OPEN:
		return ERR_UNCONFIGURED
	if bytes.is_empty():
		return ERR_INVALID_DATA
	# Native counts a submitted packet even if the subsequent send fails.
	total_sent += bytes.size()
	if unsent.is_empty():
		var sent:Array = peer.put_partial_data(bytes)
		if sent[0]!=OK:
			close("send")
			return sent[0]
		if sent[1]<bytes.size():
			unsent.append(bytes.slice(sent[1]))
	else:
		unsent.append(bytes.duplicate())
	last_send_ms = preload("res://infra/network/driver/timing.gd").wall_time_ms()
	return OK

# Desktop BeginSend submits without blocking the frame. Resume a short
# write in order, never recounting bytes or carrying data into a reconnect.
func flush_native() -> Error:
	var done := 0
	for bytes in unsent:
		var sent:Array = peer.put_partial_data(bytes)
		if sent[0]!=OK:
			close("send")
			return sent[0]
		if sent[1]<bytes.size():
			if sent[1]>0:
				unsent[done] = bytes.slice(sent[1])
			break
		done += 1
	if done>0:
		unsent = unsent.slice(done)
	return OK
