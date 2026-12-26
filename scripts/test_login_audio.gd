extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	var music = preload("res://src/infra/content/music.gd").new()
	root.add_child(music)
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 44100
	clip.stereo = true
	var samples := PackedByteArray()
	samples.resize(44100*4)
	clip.data = samples
	var args := OS.get_cmdline_user_args()
	if args.size()==1:
		var archive := ZIPReader.new()
		assert(archive.open(args[0])==OK)
		clip = preload("res://src/infra/content/pcm.gd").stream(archive.read_file("music.wav"))
		archive.close()
		assert(clip.mix_rate==44100 and clip.stereo and absf(clip.get_length()-96.05225)<0.1)
	var first:int = music.begin_login()
	assert(first>0 and not music.begin_login())
	music.login_ready(first,null)
	assert(not music.stream and not music.begin_login())
	var map_track := AudioStreamWAV.new()
	map_track.data = PackedByteArray([0,0,0,0])
	music.change(map_track)
	music.login_ready(first,clip)
	assert(music.stream==map_track and not music.playing and not music.login)
	var next:int = music.begin_login()
	music.login_ready(first,clip)
	assert(not music.stream)
	music.volume_linear = 0.25
	music.login_ready(next,clip)
	assert(music.playing and music.stream==clip and is_equal_approx(music.volume_linear,1))
	assert(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_begin==0)
	assert(clip.loop_end==clip.data.size()/4 and not music.begin_login())
	var playing := weakref(music.get_stream_playback()) as WeakRef
	music.change(map_track,true)
	music.advance(0.09,0)
	assert(music.login and music.playing and music.stream==clip and is_equal_approx(music.volume_linear,1))
	music.attach(map_track)
	assert(not music.playing and music.stream==map_track and map_track.loop_mode==AudioStreamWAV.LOOP_DISABLED)
	music.advance(0.92,0)
	assert(music.silent==2 and not music.playing and is_zero_approx(music.volume_linear))
	for i in 7:
		music.advance(1.0,0)
	assert(music.silent==9 and not music.playing)
	music.advance(1.0,0)
	assert(music.playing and is_zero_approx(music.volume_linear))
	var silent := weakref(music.get_stream_playback()) as WeakRef
	music.change(null)
	music.free()
	var deadline := Time.get_ticks_msec()+3000
	while (playing.get_ref() or silent.get_ref()) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not playing.get_ref() and not silent.get_ref())
	print("PASS login audio repeat, one request, map handoff and stale completion")
	quit()
