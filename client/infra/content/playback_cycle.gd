extends RefCounted

# One time step per coroutine wake-up. Only the owner operates the mixer.
enum Command { NONE, PLAY, LOOP, STOP }
enum Phase { IDLE, DELAY, ONCE, REPEAT }

var phase := Phase.IDLE
var remaining := 0.0
var silent := 0.0
var paused := false
var length := 0.0
var repeating := false
var gap := 0.0

func begin(seconds:float,repeat:bool,interval:=0.0,delay:=0.0,playing:=false) -> Command:
	length = seconds
	repeating = repeat
	gap = interval
	remaining = delay
	phase = Phase.DELAY
	if remaining>0:
		return Command.NONE
	return advance(0,playing)

func stop() -> Command:
	phase = Phase.IDLE
	remaining = 0
	return Command.STOP

func release():
	stop()
	paused = false
	silent = 0
	length = 0
	gap = 0
	repeating = false

func advance(delta:float,playing:bool) -> Command:
	if phase==Phase.IDLE:
		return Command.NONE
	remaining -= delta
	if remaining>0 and not is_zero_approx(remaining):
		return Command.NONE
	if phase==Phase.ONCE:
		return stop()
	if phase==Phase.DELAY:
		silent = 0
		if not repeating:
			phase = Phase.ONCE
			remaining = length
			return Command.PLAY
		if gap<=0:
			phase = Phase.IDLE
			return Command.LOOP
		phase = Phase.REPEAT
	# The first poll is immediate and counts as one interval of silence.
	remaining = minf(gap,1.0)
	if not paused and not playing:
		silent += remaining
		if silent>=gap:
			silent = 0.0
			return Command.PLAY
	return Command.NONE
