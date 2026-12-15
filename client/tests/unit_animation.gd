extends RefCounted

static func run(root,Animation,Updater,Crowd,Players):
	# Let the fixture drop its own references before checking the mixer's.
	# A single sample backs three playbacks, all stopped in one game frame.
	var pending := []
	exercise(root,Animation,Updater,Crowd,Players,pending)
	var deadline := Time.get_ticks_msec()+3000
	while pending.any(func(ref):return ref.get_ref()!=null) and Time.get_ticks_msec()<deadline:
		await root.get_tree().process_frame
	assert(pending.size()==4 and pending.all(func(ref):return ref.get_ref()==null),"Monster audio still retained")
	print("PASS monster actions, direction tables, absent cues, delayed clip and skipped first frame")

static func exercise(root,Animation,Updater,Crowd,Players,pending:Array):
	var actions := ["FightStand","NormalStand","Run","RunAttack","Wound","NormalAttack","CritAttack","Die"]
	var keys := ["fightstand","normalstand1","normalrun","normalrun","wound","attack1","attack2","die"]
	var voices := {"actors":{"9":{}},"clips":{}}
	var table := {"keys":{"9":"wolf","2":"resident"},"clips":{"wolf":[],"resident":[]}}
	var updater = Updater.new()
	assert(not updater.unit_clip("",0,"NormalStand") and not updater.unit_clip("9",0,"Unknown"))
	assert(not updater.unit_audio(updater.actors,"","RunAttack"))
	var wave := AudioStreamWAV.new()
	var bytes := PackedByteArray()
	bytes.resize(4096)
	wave.data = bytes
	pending.append(weakref(wave))
	for i in 8:
		var digest := str(i).repeat(64)
		var entry := {"sha256":digest,"url":"regions/"+digest+".zip","size":100+i}
		voices.actors["9"][keys[i]] = keys[i]
		voices.clips[keys[i]] = entry
		table.clips.wolf.append(entry)
		updater.unit_sounds[digest] = wave
	table.clips.resident.append(table.clips.wolf[0])
	updater.voice_index = voices
	for i in 8:
		assert(Animation.motion(actions[i])==keys[i] and Animation.motion(keys[i])==keys[i])
		assert(Animation.body(table,"9",i).size==100+i and Animation.body(table,"2",i).size==100)
		assert(Animation.sound(voices,"9",actions[i])==voices.clips[keys[i]])
		assert(updater.unit_audio(updater.actors,"9",actions[i])==wave)
	for resource in ["","99"]:
		assert(not Animation.body(table,resource,1) and not Animation.sound(voices,resource,"Wound"))
	assert(not Animation.motion("Idle") and not Animation.sound(voices,"9","Idle"))
	assert(not Animation.body(table,"9",8) and not Animation.body(table,"9",-1))
	table.clips.wolf[1] = null
	assert(not Animation.body(table,"9",1))
	table.clips.wolf.pop_back()
	assert(not Animation.body(table,"9",0))
	updater.free()

	var players = Players.new()
	root.add_child(players)
	var crowd = Crowd.new()
	var actor := [49,9,true]
	var row := {"portal":false,"actor":actor,"phase":0.6,"key":"9/0/attack1"}
	players.sync(crowd.sounds([row],0),90)
	assert(not players.live)
	crowd.clips[row.key] = {"frames":[0,1,2,3],"sound":wave}
	players.sync(crowd.sounds([row],0),90)
	var source = players.live[actor].source
	assert(source.playing)
	pending.append(weakref(source.get_stream_playback()))
	source.stop()
	for phase in [0.6,0.7,0.9]:
		row.phase = phase
		players.sync(crowd.sounds([row],0),90)
		assert(not source.playing)
	row.phase = 0.32
	players.sync(crowd.sounds([row],0),90)
	assert(source.playing)
	pending.append(weakref(source.get_stream_playback()))
	source.stop()
	row.key = "9/0/wound"
	crowd.clips[row.key] = {"frames":[0,1,2,3],"sound":wave}
	players.sync(crowd.sounds([row],0),90)
	assert(source.playing)
	pending.append(weakref(source.get_stream_playback()))
	row.portal = true
	players.sync(crowd.sounds([row],0),90)
	assert(not players.live and not source.playing)
	players.free()
