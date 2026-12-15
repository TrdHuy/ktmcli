extends RefCounted

var started := {}
var half_trip := 0
var displayed := -1
var samples := 0
var waiting := 0
var previous := -1
var wall := 0
const INTERVAL := {23:10000,112:800,613:2000}
var deadlines := {}

func due(command:int,now:int) -> bool:
	if not deadlines.has(command) or now<deadlines[command]:
		return false
	deadlines[command] = now+INTERVAL[command]
	return true

func enter(now:int):
	for command in INTERVAL:
		deadlines[command] = now+INTERVAL[command]
	waiting = 0

func sent(command:int,now:int):
	if command in [23,107,112,114,613]:
		started[command] = now

func received(command:int,now:int):
	waiting = 0
	if command==613:
		samples += 1
		displayed = now-started.get(613,0)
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
	if started.has(613):
		return ""
	sent(613,now)
	return result

func label(now:int) -> int:
	return 9999 if started.has(613) and now-started[613]>=10000 else displayed
