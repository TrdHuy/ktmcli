extends AudioStreamPlayer

var interval := 0.0
var silent := 0

func change(clip:AudioStreamWAV):
	stop()
	stream = clip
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
