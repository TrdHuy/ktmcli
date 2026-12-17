extends "res://infra/network/driver/link.gd"

# Keep a single owner for transport. Totals on Link span reconnects,
# while the native bridge reports counters for this connection only.
var transport:RefCounted
var counted_tx := 0
var counted_rx := 0
var announced := false

func sync_status():
	var status:Dictionary = transport.status()
	state = status.state
	remote = status.remote
	deadline = status.deadline
	reason = status.reason
	last_send_ms = status.last_send_ms
	total_sent += status.sent-counted_tx
	total_received += status.received-counted_rx
	counted_tx = status.sent
	counted_rx = status.received
	if not announced and counted_tx>0 and counted_rx>0:
		announced = true
		print("KTM_TCP native TX RX")

func open(port:int,now:int,host:="127.0.0.1") -> bool:
	if state!=State.NEW or port<=0 or port>65535 or host.is_empty():
		return false
	if not ClassDB.class_exists(&"KtmTransport"):
		push_error("KTM_TCP missing extension")
		return false
	transport = ClassDB.instantiate(&"KtmTransport") as RefCounted
	var ok:bool = transport.open(port,now,host)
	sync_status()
	return ok

func poll(now:int) -> bool:
	if state not in [State.OPENING,State.OPEN]:
		return false
	var ok:bool = transport.poll(now)
	sync_status()
	return ok

func close(cause:="closed"):
	if not transport:
		super.close(cause)
		return
	transport.close(cause)
	sync_status()

func read() -> PackedByteArray:
	if state!=State.OPEN:
		return []
	var bytes:PackedByteArray = transport.read()
	sync_status()
	return bytes

func write(bytes:PackedByteArray) -> Error:
	if state!=State.OPEN:
		return ERR_UNCONFIGURED
	var outcome:int = transport.write(bytes,preload("res://infra/network/driver/timing.gd").wall_time_ms())
	sync_status()
	return outcome as Error
