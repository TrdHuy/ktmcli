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

func open(port:int,now:int) -> bool:
	if state!=State.NEW or port<=0 or port>65535:
		return false
	remote = qa_host() + ":%d"%port
	state = State.OPENING
	deadline = now+FIRST_BYTE_MS
	if peer.connect_to_host(qa_host(),port)!=OK:
		close("connect")
		return false
	return true

func close(cause:="closed"):
	if state==State.CLOSED:
		return
	state = State.CLOSED
	deadline = -1
	reason = cause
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
	return true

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
	var error:Error = peer.put_data(bytes)
	if error!=OK:
		close("send")
	else:
		last_send_ms = preload("res://infra/network/driver/timing.gd").wall_time_ms()
	return error

# Physical iPhone QA only. The simulator and other platforms keep loopback.
static func qa_host() -> String:
	var host := OS.get_environment("KTM_QA_HOST")
	if OS.get_name()=="iOS" and host.is_valid_ip_address() and host.begins_with("192.168.") and host.count(".")==3:
		return host
	return "127.0.0.1"
