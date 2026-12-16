extends RefCounted

enum Mode { IN, OUT, IN_OUT }
var mode := Mode.IN
var duration := 0.0
var repeating := false
var running := false
var alpha := 1.0
var elapsed := 0.0
var at_end := false
var rising := true

func enable():
	running = true
	start_leg(mode!=Mode.OUT)

func start_leg(up:bool):
	elapsed = 0.0
	at_end = false
	rising = up
	alpha = 0.0 if rising else 1.0

func disable():
	running = false

func advance(delta:float) -> float:
	if not running:
		return alpha
	# The coroutine presents both endpoints for a frame before resuming.
	if at_end:
		if mode==Mode.IN_OUT and rising:
			start_leg(false)
		elif repeating:
			start_leg(mode!=Mode.OUT)
		else:
			disable()
		return alpha
	elapsed += delta
	at_end = elapsed>=duration
	var ratio := 1.0 if at_end else elapsed/duration
	alpha = ratio if rising else 1.0-ratio
	return alpha
