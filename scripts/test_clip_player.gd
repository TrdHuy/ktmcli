extends SceneTree

const Factory = preload("res://src/object_factory.gd")
const Recorder = preload("res://src/infra/content/voice_recorder.gd")

func _initialize():
	launch.call_deferred()

func launch():
	var refs := []
	control(refs)
	trim(refs)
	var deadline := Time.get_ticks_msec()+3000
	while refs.any(func(r):return r.get_ref()!=null) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(refs.all(func(r):return r.get_ref()==null))
	print("PASS clip lifecycle, callbacks, trimming and replay")
	quit()

func control(refs:Array):
	var p := Factory.make_standalone_audio_player()
	root.add_child(p)
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 44100
	var data := PackedByteArray()
	data.resize(88200)
	sample.data = data
	refs.append(weakref(sample))
	p.observe = true
	p.delay = 1
	p.begin()
	assert(p.events==[&"play"] and not p.playing)
	p.sound = sample
	p._process(0.75)
	assert(not p.playing)
	p._process(0.25)
	assert(p.stream==sample and p.playing)
	p.volume = 0.35
	assert(is_equal_approx(p.volume_linear,0.35))
	p.pause_clip()
	assert(p.stream_paused)
	p.resume_clip()
	assert(not p.stream_paused)
	p._process(1)
	assert(not p.playing and p.events==[&"play",&"pause",&"resume",&"stop"])
	p.events.clear()
	p.delay = 0
	p.repeating = true
	p.begin()
	assert(p.playing and p.stream!=sample)
	assert(p.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and p.stream.loop_end==44100)
	assert(sample.loop_mode==AudioStreamWAV.LOOP_DISABLED)
	p.halt()
	p.gap = 2
	p.begin()
	assert(not p.playing and p.stream==sample)
	p._process(1)
	assert(p.playing)
	p.release()
	assert(not p.playing and not p.sound and not p.stream and not p.is_processing())
	assert(p.gap==0 and p.volume==0 and not p.repeating and not p.observe)
	assert(p.events==[&"play",&"stop",&"play",&"destroyed"])
	p.release()
	var fresh := Factory.make_standalone_audio_player()
	assert(fresh!=p and fresh.volume==1.0 and not fresh.sound and not fresh.repeating)
	assert(fresh.delay==0 and fresh.gap==0 and fresh.events.is_empty())
	fresh.free()
	assert(p.events.size()==4)
	p.free()

func trim(refs:Array):
	var r := Recorder.new()
	root.add_child(r)
	var frames := PackedFloat32Array()
	frames.resize(100)
	frames.fill(0.5)
	for duration in [50.5,101.5]:
		assert(r.record(true) and not r.input)
		r.capture_seconds = 0.0
		r._process(duration/44100.0)
		r.feed(frames)
		assert(r.stop_recording() and r.result_data.size()==int(duration))
		assert(r.result_data[0]==191)
		if duration>100:
			assert(r.result_data[100]==127)
		r.preview()
		refs.append(weakref(r.player.stream))
		assert(r.player.playing and r.player.stream.data.size()==2*int(duration))
	r.play(PackedByteArray([0,127,255]))
	assert(r.samples.is_empty() and r.player.sound==r.player.stream)
	assert(r.player.stream.data.decode_s16(0)==-32512)
	r.release()
	assert(not r.player.sound and not r.player.stream)
	r.free()
