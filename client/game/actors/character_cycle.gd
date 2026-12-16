extends RefCounted

# The sprite cursor is shared by a role's actions. Walk, run and the
# running attack continue it. Idle starts a fresh clip at frame zero.
var layer := ""
var facing := -1
var cursor := 0
var shown := 0
var delay := 0.0
var period := 0.0
var playback := 0
var audible := false

func interrupt(slot:int):
	layer = ""
	cursor = slot
	shown = maxi(0,slot)
	audible = false

func sample(delta:float,key:String,direction:int,count:int,span:float,stride:bool) -> int:
	assert(count>0)
	# A move speed update reissues the movement action at its new speed.
	if layer!=key or facing!=direction or not is_equal_approx(period,span):
		period = span
		layer = key
		facing = direction
		if not stride:
			cursor = -1
		audible = false
	else:
		delay -= delta
		if delay>0.000001:
			return shown
	cursor += 1
	if cursor>=count:
		# At the repeat boundary the coroutine yields one update, keeping
		# the last visible frame. No catch-up loop on a slow render tick.
		cursor = -1
		delay = 0.0
		shown = mini(shown,count-1)
		return shown
	if cursor==0:
		playback += 1
		audible = true
	shown = cursor
	delay = span/count
	return shown
