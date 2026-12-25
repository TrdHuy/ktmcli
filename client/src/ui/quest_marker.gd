extends RefCounted

const PREFIX := [0,1001,1022,1002,1023,1003,1024]

# Both local and mini map sprites use a 20-frame, two-second loop.
var timing := preload("res://ui/sprite_timing.gd").new()

func _init():
	restart()

func restart():
	timing.start(20,2.0)

func advance(delta:float) -> bool:
	return timing.advance(delta)

func sprite(state:int) -> String:
	if state<1 or state>=PREFIX.size():
		return ""
	return "%d-%d"%[PREFIX[state],timing.index+1]
