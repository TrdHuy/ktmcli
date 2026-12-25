extends RefCounted

# Yielding N frames can finish immediately. A timed wait always suspends
# until at least the next frame, even if the duration is zero.
var frame := -1
var deadline := 0

func skip(count:int,current:int=Engine.get_process_frames()):
	frame = current+maxi(count,0)
	deadline = 0

func delay(seconds:float,now:int,current:int=Engine.get_process_frames()):
	frame = current+1
	deadline = now+ceili(maxf(seconds,0.0)*1000.0)

func take(current:int=Engine.get_process_frames(),now:=0) -> bool:
	if frame<0 or current<frame or now<deadline:
		return false
	frame = -1
	return true
