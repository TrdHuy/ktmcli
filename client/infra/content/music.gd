extends AudioStreamPlayer

var interval := 0.0
var silent := 0
var settings_in := 0.2
var last_level := -1

func change(clip:AudioStreamWAV):
	stop()
	stream = clip
	settings_in = 0.2
	last_level = -1
	interval = 0.0
	silent = 0
	if clip:
		poll(0.0)

func poll(delta:float):
	if not stream or stream_paused:
		return
	interval -= delta
	if interval>0:
		return
	# The first poll runs immediately. A slow frame never replays missed polls.
	interval = 1.0
	if not playing:
		silent += 1
		if silent>=10:
			silent = 0
			play()

func advance(delta:float,level:int):
	if not stream:
		return
	settings_in -= delta
	if settings_in<=0.0 or is_zero_approx(settings_in):
		settings_in = 0.2
		if last_level!=level:
			volume_linear = clampf(level/100.0,0,1)
			last_level = level
	poll(delta)
