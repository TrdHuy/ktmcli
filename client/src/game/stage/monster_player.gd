extends RefCounted

# A renderer owns its playback clock. Navigation and combat timers must not
# advance a clip before its sprite set and optional audio have arrived.
var key := ""
var serial := -1
var cursor := 0
var shown := -1
var last_time := 0.0
var wait := 0.0
var ended := false
var voiced := false
var disabled := false
var resume_stand := false
var image
var rect
var seen := 0
var period := 1.0
var repeat := false
var remaining := 0

func clear():
	key = ""
	serial = -1
	cursor = 0
	shown = -1
	last_time = 0.0
	wait = 0.0
	ended = false
	voiced = false
	disabled = false
	resume_stand = false
	image = null
	rect = null
	seen = 0
	period = 1.0
	repeat = false
	remaining = 0

func bind(next:String,revision:int,unit:Dictionary,now:float):
	var action := next.get_slice("/",2)
	# Both attack calls continue the prior cursor, even if it is past
	# the end of the new clip. Only cursor zero can start its sound.
	var carry := action in ["attack1","attack2"]
	repeat = not carry and action not in ["die","wound"]
	remaining = maxi(1,unit.get("attack_count",1)) if carry else 1
	period = unit.get("period",1.0)
	if action=="die":
		period = 0.5
	elif action=="normalstand1" or action=="fightstand":
		period = 1.0
	elif not carry and unit.has("dash_time") and unit.get("left",0.0)<=0:
		period = unit.dash_time
	key = next
	serial = revision
	if not carry:
		cursor = -1
	shown = -1
	ended = false
	voiced = false
	last_time = now
	wait = 0.0

func sample(now:float,count:int,paused:bool,delay:=0.0) -> int:
	var elapsed := maxf(0,now-last_time)
	last_time = now
	if ended or paused or count<=0:
		return shown
	wait -= elapsed
	if wait>0.000001:
		return shown
	# Unity resumes its coroutine at most once per rendered frame.
	cursor += 1
	if cursor>=count:
		if repeat:
			cursor = -1
			wait = delay
		else:
			# Each attack completion starts the next with the same cursor.
			# Do not wrap to zero, play another sound, or touch combat time.
			remaining -= 1
			ended = remaining==0
			wait = 0.0
		return shown
	shown = cursor
	voiced = voiced or cursor==0
	wait = period/count
	return shown
