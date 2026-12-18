extends Node

const Speech = preload("res://infra/content/speech.gd")
const RATE := 44100
const LIMIT := RATE*10
var player := preload("res://infra/content/clip_player.gd").new()
var input:AudioStreamPlayer
var capture:AudioEffectCapture
var bus := ""
var samples := PackedFloat32Array()
var result_data := PackedByteArray()
var recording := false
var deadline := 0
var source_frames := 0
var capture_seconds := -1.0
var previous := 0.0

func _ready():
	add_child(player)
	set_process(false)

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_PAUSED and input:
		close_input()

func _exit_tree():
	release()

func record(samples_only:=false) -> bool:
	release()
	if not samples_only:
		if OS.has_feature("web") or not ProjectSettings.get_setting("audio/driver/enable_input",false):
			return false
		if OS.has_feature("android") and not "android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
			return false
		# Isolate the capture stream and mute the bus before starting the input.
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		bus = "VoiceInput%d"%get_instance_id()
		AudioServer.set_bus_name(index,bus)
		AudioServer.set_bus_mute(index,true)
		capture = AudioEffectCapture.new()
		capture.buffer_length = 1.0
		AudioServer.add_bus_effect(index,capture)
		input = AudioStreamPlayer.new()
		input.bus = bus
		input.stream = AudioStreamMicrophone.new()
		add_child(input)
		capture_seconds = 0.0
		deadline = Time.get_ticks_msec()+10000
		input.play()
		set_process(true)
	recording = true
	return true

func _process(delta:float):
	if capture_seconds>=0.0:
		capture_seconds += delta
	drain_input()
	if deadline and Time.get_ticks_msec()>=deadline:
		close_input()

func drain_input():
	if capture:
		var count := capture.get_frames_available()
		if count>0:
			feed_stereo(capture.get_buffer(count),roundi(AudioServer.get_mix_rate()))

func feed(data:PackedFloat32Array):
	if recording and samples.size()<LIMIT:
		samples.append_array(data.slice(0,mini(data.size(),LIMIT-samples.size())))
		if samples.size()==LIMIT:
			close_input()

func feed_stereo(frames:PackedVector2Array,rate:int):
	if not recording or frames.is_empty() or rate<=0 or samples.size()>=LIMIT:
		return
	# Carry the fractional sample position across mixer blocks, including 48 kHz devices.
	var output := PackedFloat32Array()
	var next := samples.size()*rate
	for frame in frames:
		var value := (frame.x+frame.y)*0.5
		while next<=source_frames*RATE and samples.size()+output.size()<LIMIT:
			output.append(lerpf(previous,value,1.0-(source_frames*RATE-next)/float(RATE)))
			next += rate
		previous = value
		source_frames += 1
	feed(output)

func close_input():
	deadline = 0
	set_process(false)
	if input:
		input.stop()
		input.stream = null
		input.queue_free()
		input = null
	if not bus.is_empty():
		var index := AudioServer.get_bus_index(bus)
		if index>0:
			AudioServer.remove_bus(index)
		bus = ""
	capture = null

func stop_recording() -> bool:
	if not recording:
		return false
	drain_input()
	close_input()
	recording = false
	# Match the elapsed game time of a fixed 10-second mono input clip.
	# The in-memory feed has no device clock and uses its supplied sample count.
	if capture_seconds>=0 and not samples.is_empty():
		var count := clampi(int(capture_seconds*RATE),0,LIMIT)
		var actual := samples.size()
		samples.resize(count)
		for i in range(actual,count):
			samples[i] = 0.0
	result_data = Speech.encode(samples)
	return not result_data.is_empty()

func preview():
	if recording or samples.is_empty():
		return
	player.halt()
	# Preview the recorded samples, not the lower-resolution network message.
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var data := PackedByteArray()
	data.resize(samples.size()*2)
	for i in samples.size():
		data.encode_s16(i*2,clampi(roundi(samples[i]*32768),-32768,32767))
	clip.data = data
	player.sound = clip
	player.begin()

func play(bytes:PackedByteArray):
	if bytes.is_empty():
		return
	release()
	player.sound = Speech.playback(bytes)
	player.begin()

func release():
	close_input()
	recording = false
	source_frames = 0
	previous = 0.0
	capture_seconds = -1.0
	player.halt()
	player.sound = null
	player.stream = null
	samples = PackedFloat32Array()
	result_data = PackedByteArray()
