extends RefCounted

var clock_bridge:RefCounted
var clock_markers := {}
var started := {}
var half_trip := 0
var displayed := -1
var samples := 0
var waiting := 0
var previous := -1
var wall := 0
const SYNC_EVERY := 60
const PING_TIMEOUT_MS := 20000
var ticks := 0
var local_minus_server := 0
const INTERVAL := {23:10000,112:800,613:2000}
var deadlines := {}

func ready(command:int,now:int) -> bool:
	return deadlines.has(command) and now>=deadlines[command]

func due(command:int,now:int) -> bool:
	if not ready(command,now):
		return false
	restart(command,now)
	return true

func restart(command:int,now:int):
	deadlines[command] = now+INTERVAL[command]

func remove(command:int):
	deadlines.erase(command)

func clear():
	deadlines.clear()

func enter(now:int):
	for command in INTERVAL:
		restart(command,now)
	waiting = 0
	# Trả lời tới trong lúc chuyển bản đồ không tới được received(). Còn giữ lượt đo cũ thì sample() không gửi nữa.
	started.erase(613)

func sent(command:int,now:int):
	if command in [23,107,112,114,613]:
		started[command] = now

func received(command:int,now:int):
	waiting = 0
	if command==613:
		if not started.has(613):                             # trả lời muộn của lượt đo đã bỏ
			return
		samples += 1
		displayed = now-started[613]
		if displayed<=0:
			displayed = 20
		started.erase(613)
	elif command in [23,107,112,114]:
		half_trip = int((now-started.get(command,0))/2.0)

func position_due(now:int) -> bool:
	return due(112,now)

func sample(role:int,now:int,clock:int) -> String:
	if not due(613,now):
		return ""
	var result := "%d:%d:%d"%[role,0 if previous<0 else now-previous,0 if previous<0 else clock-wall]
	previous = now
	wall = clock
	# Every two-second tick advances both source clocks and the disconnect
	# counter. Only the answer to the outstanding check permits another send.
	waiting += 1
	ticks += 1
	if started.has(613):
		return ""
	sent(613,now)
	return result

func label(now:int) -> int:
	return 9999 if started.has(613) and now-started[613]>=10000 else displayed

func expired(debug:bool) -> bool:
	return not debug and waiting*INTERVAL[613]>PING_TIMEOUT_MS

func clock_request(role:int,local_ms:int) -> String:
	if ticks<SYNC_EVERY:
		return ""
	ticks = 0
	return "%d:%d"%[role,local_ms*10000]

# Current QA records the sample without replying. Keep optional clock replies
# distinct from the heartbeat offset used to expire gameplay effects.
func clock_reply(role:int,packet:PackedByteArray,now_ticks:int):
	adjust_clock(831,role,packet.get_string_from_utf8(),now_ticks)

func adjust_clock(command:int,role:int,body:String,now_ticks:int):
	var offset := local_minus_server
	var native:int = clock_bridge.adjusted_offset(offset,command,role,body,now_ticks)
	if not clock_markers.has(command):
		print("KTM_CLOCK native ",command)
		clock_markers[command] = true
	local_minus_server = native

# The SDK clock survives connection teardown. Ping samples and deadlines do not.
func _init(previous_offset:=0):
	local_minus_server = previous_offset
	clock_bridge = KtmTiming.new()

func verification_stamp(local_ms:int) -> int:
	return clock_bridge.stamp_for(local_minus_server,local_ms)

# Unlike the periodic sample (831), the initial sync (105) has no latency cap.
# Server-initiated sync (832) already includes the transit adjustment.
func sync_reply(role:int,body:String,now_ticks:int,round_trip:=true):
	adjust_clock(105 if round_trip else 832,role,body,now_ticks)

static func wall_time_ms() -> int:
	return 62135596800000+int(Time.get_unix_time_from_system()*1000)+int(Time.get_time_zone_from_system().bias)*60000
