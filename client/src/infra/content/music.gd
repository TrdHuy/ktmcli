extends AudioStreamPlayer

const Cycle = preload("res://infra/content/playback_cycle.gd")
var cycle := Cycle.new()
var silent:int:
	get: return int(cycle.silent)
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

# Start counting map silence at 100%. The login scene still owns the
# speaker until the loading panel finishes its final short wait.
func change(clip:AudioStreamWAV,keep_login:=false):
	cycle.release()
	if clip:
		cycle.begin(clip.get_length(),true,10.0)
	if not (login and keep_login):
		attach(clip)

func attach(clip:AudioStreamWAV):
	revision += 1
	login = false
	stop()
	stream = clip
	settings_in = 0.2
	last_level = -1

func poll(delta:float):
	if login or not stream:
		return
	cycle.paused = stream_paused
	if cycle.advance(delta,playing)==Cycle.Command.PLAY:
		play()

func advance(delta:float,level:int):
	if login:
		cycle.advance(delta,false)
		return
	if not stream:
		return
	settings_in -= delta
	if settings_in<=0.0 or is_zero_approx(settings_in):
		settings_in = 0.2
		if last_level!=level:
			volume_linear = clampf(level/100.0,0,1)
			last_level = level
	poll(delta)
