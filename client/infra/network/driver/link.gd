extends RefCounted

# A connection is single-use. The owner creates a fresh one only for an
# explicit new session. A partial frame counts as the first server response.
enum State { NEW, OPENING, OPEN, CLOSED }
const FIRST_BYTE_MS := 15000
var peer = StreamPeerTCP.new()
var state := State.NEW
var deadline := -1
var reason := ""

func open(port:int,now:int) -> bool:
	if state!=State.NEW or port<=0 or port>65535:
		return false
	state = State.OPENING
	deadline = now+FIRST_BYTE_MS
	if peer.connect_to_host("127.0.0.1",port)!=OK:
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
	return result[1]

func write(bytes:PackedByteArray) -> Error:
	if state!=State.OPEN:
		return ERR_UNCONFIGURED
	if bytes.is_empty():
		return ERR_INVALID_DATA
	var error:Error = peer.put_data(bytes)
	if error!=OK:
		close("send")
	return error
