extends AudioStreamPlayer

const Cycle = preload("res://infra/content/playback_cycle.gd")

var sound:AudioStreamWAV
var delay := 0.0
var repeating := false
var gap := 0.0
var volume := 1.0:
	set(value):
		volume = value
		volume_linear = clampf(value,0,1)
var cycle := Cycle.new()
var waiting := 0.0

# Optional notification queue. A caller can drain these in order without
# retaining another scene or routing a callback back up the node tree.
var observe := false
var events:Array[StringName] = []

func _ready():
	set_process(false)

func notify_event(kind:StringName):
	if observe:
		events.append(kind)

func begin():
	cycle.stop()
	waiting = delay
	if waiting>0:
		set_process(true)
	else:
		activate()
	notify_event(&"play")

func activate():
	waiting = 0
	if not sound:
		set_process(false)
		return
	volume_linear = clampf(volume,0,1)
	# Loop flags belong to a stream in Godot, but to a source in Unity.
	# Do not mutate a clip that can be shared by different players.
	var loop := repeating and gap<=0
	var mode := AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	var active := sound
	if active.loop_mode!=mode or (loop and (active.loop_begin!=0 or active.loop_end!=roundi(sound.mix_rate*sound.get_length()))):
		active = sound.duplicate()
		active.loop_mode = mode
		active.loop_begin = 0
		active.loop_end = roundi(sound.mix_rate*sound.get_length())
	if stream!=active:
		stream = active
	run(cycle.begin(sound.get_length(),repeating,gap,0,playing))

func run(command:int):
	if command==Cycle.Command.STOP:
		halt()
		return
	if command in [Cycle.Command.PLAY,Cycle.Command.LOOP]:
		play()
	set_process(cycle.phase!=Cycle.Phase.IDLE)

func _process(delta:float):
	if waiting>0:
		waiting -= delta
		if waiting<=0:
			activate()
		return
	cycle.gap = gap
	run(cycle.advance(delta,playing))

func halt():
	waiting = 0
	cycle.stop()
	set_process(false)
	stop()
	notify_event(&"stop")

func pause_clip():
	stream_paused = true
	cycle.paused = true
	notify_event(&"pause")

func resume_clip():
	stream_paused = false
	cycle.paused = false
	notify_event(&"resume")

func release():
	set_process(false)
	stop()
	stream_paused = false
	stream = null
	sound = null
	cycle.release()
	delay = 0
	waiting = 0
	repeating = false
	gap = 0
	volume = 0
	notify_event(&"destroyed")
	observe = false
