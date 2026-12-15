extends AudioStreamPlayer

var interval := 0.0
var silent := 0
var settings_in := 0.2
var last_level := -1
var login := false
var revision := 0

# Login, server choice and role selection share one scene, even after a
# rejected sign-in. A map transition cancels delayed login audio.
func begin_login() -> int:
	if login:
		return 0
	change(null)
	login = true
	return revision

func login_ready(request:int,clip:AudioStreamWAV):
	if not login or request!=revision or not clip or stream:
		return
	clip.loop_begin = 0
	clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
	if clip.loop_end<=0:
		return
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	volume_linear = 1.0
	stream = clip
	play()


func change(clip:AudioStreamWAV):
	revision += 1
	login = false
	stop()
	stream = clip
	settings_in = 0.2
	last_level = -1
	interval = 0.0
	silent = 0
	if clip:
		poll(0.0)

func poll(delta:float):
	if login or not stream or stream_paused:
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
