extends RefCounted

# Each animation waits a full interval after displaying the current sprite.
# A delayed Unity coroutine resumes once and starts a new wait from there.
var index := 0
var count := 0
var interval := 0.0
var elapsed := 0.0
var playing := false

func start(frames:int,seconds:float):
	index = 0
	count = frames
	elapsed = 0.0
	playing = frames>0 and seconds>0.0
	interval = seconds/frames if playing else 0.0

func advance(delta:float,loop:bool=true) -> bool:
	if not playing:
		return false
	elapsed += maxf(0.0,delta)
	if elapsed<interval:
		return false
	elapsed = 0.0
	index += 1
	if index>=count:
		if not loop:
			playing = false
			return false
		index = 0
	return true
