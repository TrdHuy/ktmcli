extends SceneTree

func _initialize():
	test.call_deferred()

func test():
	var references := []
	var buses := AudioServer.bus_count
	check_pool(references)
	check_capture()
	assert(AudioServer.bus_count==buses)
	# The dummy mixer releases its references on the next mix.
	var deadline := Time.get_ticks_msec()+3000
	while references.any(func(item):return item.get_ref()!=null) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(references.all(func(item):return item.get_ref()==null))
	print("PASS speech pool reuse, delayed playback, recorder lifecycle")
	quit()

func check_pool(refs:Array):
	var pool := preload("res://src/infra/content/speech_pool.gd").new()
	root.add_child(pool)
	var left := pool.acquire(44100,1,44100)
	var right := pool.acquire(22050,1,44100)
	var stereo := pool.acquire(44100,2,44100)
	assert(left.get_length()==1 and right.get_length()==0.5)
	assert(stereo.stereo and stereo.get_length()==0.5)
	assert(not pool.acquire(7,2,44100))
	var first := pool.play_at(left,Vector3.RIGHT,1,true)
	refs.append(weakref(first))
	refs.append(weakref(left))
	assert(first.remaining==44100 and first.panner.pan==1)
	var second := pool.play_at(right,Vector3.LEFT,1,true)
	assert(first!=second and second.panner.pan==-1)
	pool._process(44099)
	assert(not first.playing and first.remaining==1)
	pool._process(1)
	assert(first.playing and second.playing and not pool.is_processing())
	refs.append(weakref(first.get_stream_playback()))
	pool.stop_all()
	assert(not first.playing and not second.playing)
	var reused := pool.play_at(stereo,Vector3.UP,1,true)
	assert(reused==first and reused.panner.pan==0 and pool.clips==[left])
	assert(pool.find_clip(44100,1)==left and not pool.find_clip(44100,2))
	assert(pool.acquire(44100,2,44100)!=left)
	assert(pool.acquire(44100,1,22050)==left and left.mix_rate==44100 and pool.clips.is_empty())
	pool.stop_all()
	assert(not first.playing and first.remaining==0)
	assert(pool.play_at(right,Vector3.ZERO,0,false,false)==first)
	assert(first.playing and pool.clips.is_empty())
	second.free()
	pool.stop_all()
	assert(pool.available()==first and pool.sources.size()==1)
	pool.free()

func check_capture():
	var recorder := preload("res://src/infra/content/voice_recorder.gd").new()
	root.add_child(recorder)
	assert(recorder.record(true) and recorder.input==null)
	recorder.feed(PackedFloat32Array([-1,0,1]))
	# A silent player stands in for the active device. Never call record(false).
	recorder.input = AudioStreamPlayer.new()
	recorder.add_child(recorder.input)
	recorder.deadline = Time.get_ticks_msec()+10000
	recorder.notification(NOTIFICATION_APPLICATION_PAUSED)
	assert(recorder.input==null and recorder.deadline==0 and recorder.stop_recording())
	assert(recorder.result_data==PackedByteArray([0,127,255]))
	root.remove_child(recorder)
	assert(recorder.samples.is_empty() and recorder.result_data.is_empty() and not recorder.recording)
	recorder.free()
