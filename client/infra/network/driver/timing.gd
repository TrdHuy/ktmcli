extends RefCounted

var started := {}
var half_trip := 0
var displayed := -1
var waiting := 0
var previous := -1
var wall := 0
var next_position := 0
var next_check := 0

func enter(now:int):
	next_position = now+800
	next_check = now+2000
	waiting = 0

func sent(command:int,now:int):
	if command in [23,107,112,114,613]:
		started[command] = now

func received(command:int,now:int):
	waiting = 0
	if command==613:
		displayed = now-started.get(613,0)
		if displayed<=0:
			displayed = 20
		started.erase(613)
	elif command in [23,107,112,114]:
		half_trip = int((now-started.get(command,0))/2.0)

func position_due(now:int) -> bool:
	if now<next_position:
		return false
	next_position = now+800
	return true

func sample(role:int,now:int,clock:int) -> String:
	if now<next_check:
		return ""
	next_check = now+2000
	var result := "%d:%d:%d"%[role,0 if previous<0 else now-previous,0 if previous<0 else clock-wall]
	previous = now
	wall = clock
	waiting += 1
	sent(613,now)
	return result

func label(now:int) -> int:
	return 9999 if started.has(613) and now-started[613]>=10000 else displayed
