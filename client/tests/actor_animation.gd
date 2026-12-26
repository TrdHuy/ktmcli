extends RefCounted

static func run(root,Library,Updater,Field,Services):
	check_pending_turn(root,Field)
	var library = Library.new(false,false)
	assert(not library.deferred and not Library.new(false,true).deferred)
	assert(Library.new(true,false).deferred and not Library.new(true,true).deferred)
	var table := {"sword":{"normal":{},"ride":{}}}
	for pose in ["FightStand","NormalStand","Walk","Run","RunAttack","Wound","Die","NormalAttack","CritAttack","Magic","Sit","Jump"]:
		var name:String = "Run" if pose=="RunAttack" else pose
		table.sword.normal[pose] = "Ground"+name
		table.sword.ride[pose] = "" if pose in ["Sit","Jump"] else "Ride"+name
		assert(library.action(table,"sword",pose,false)=="Ground"+name)
		assert(library.action(table,"sword",pose,true)==table.sword.ride[pose])
	assert(not library.action(table,"missing","Run",false))
	assert(not library.action(table,"sword","Missing",false))
	table.sword.ride.Run = "../bad"
	assert(not library.action(table,"sword","Run",true))

	var updater = Updater.new()
	root.add_child(updater)
	updater.animations = library
	var batch:Dictionary = updater.actors
	assert(updater.animation_ready(batch))
	updater.animations = Library.new(true,false)
	var tree = root.get_tree()
	tree.process_frame.connect(updater.retire_index,CONNECT_ONE_SHOT)
	assert(not await updater.animation_ready(batch))
	assert(await updater.animation_ready(updater.actors))
	updater.free()

	var field = Field.new()
	root.add_child(field)
	field.online = true
	field.riding = true
	field.suit = {"Head":"h","Armor":"a","Rider":"r","Weapon":"sword","Mantle":""}
	field.visuals = {"cues":{"male":{"RideRun":{"SoundName":"gallop"}},"female":{"RideRun":{"SoundName":"trot"}}}}
	field.state = {"action":"FreeRun","fraction":0.1,"cue":"step"}
	assert(not field.suit_frame(true,0.1))
	field.apply_outfit_voice()
	assert(not field.state.cue)
	var job:Dictionary = field.wardrobe.take()
	assert(job.action=="Run")
	field.wardrobe.complete(job,{"action":"RideRun","parts":{"Armor":{"image":1,"frames":{0:{5:[]}}}},
		"order":{"DEFAULT":{"Dirs":{str(job.direction):[5.0]}}}})
	assert(field.suit_frame(true,0.1))
	field.apply_outfit_voice()
	# Movement continues the previous cursor. With one sprite this is
	# already the repeat boundary, so its sound starts on the next tick.
	assert(not field.state.cue)
	assert(field.suit_frame(true,0.1))
	field.apply_outfit_voice()
	assert(field.state.cue=="gallop" and field.state.voice_pose=="RideRun")
	var services = Services.new()
	root.add_child(services)
	services.audio(field.state,false)
	assert(services.speakers.voice.pose=="RideRun")
	field.female = true
	field.apply_outfit_voice()
	assert(field.state.cue=="trot")
	field.wardrobe.reset()
	assert(not field.wardrobe.poses)
	assert(not field.suit_frame(true,0.1))
	field.wardrobe.complete(field.wardrobe.take(),{})
	field.apply_outfit_voice()
	assert(not field.state.cue and not field.state.voice_pose)
	services.audio(field.state,false)
	assert(not services.speakers.voice.pose)
	field.free()
	services.free()
	print("PASS character action modes, invalid names, retired browser loads and mounted voice")

static func check_pending_turn(root,Field):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.suit = {"Head":"h","Armor":"a","Rider":"","Weapon":"sword","Mantle":""}
	game.pad.octant = 1
	var loop = game.leader_action.cycle
	# Keep the last still sprite until the first movement strip arrives.
	assert(not game.suit_frame(false,0))
	var idle:Dictionary = game.wardrobe.take()
	game.wardrobe.cache[idle.key] = [["idle",0],["idle",1]]
	game.wardrobe.pending = ""
	assert(game.suit_frame(false,0)==["idle",0])
	assert(game.suit_frame(true,0,0.6)==["idle",0])
	var run:Dictionary = game.wardrobe.take()
	game.wardrobe.cache[run.key] = [["run",0],["run",1],["run",2],["run",3]]
	game.wardrobe.poses[run.key] = "Run"
	game.wardrobe.pending = ""
	assert(game.suit_frame(true,0)==["run",1])
	game.pad.octant = 2
	game.motion.walking = true
	game.speed = 30
	# While turning, keep the old cadence, facing, sound and repeat boundary.
	assert(game.suit_frame(true,0,0.19)==["run",1])
	assert(game.suit_frame(true,0,0.01)==["run",2])
	assert(game.suit_frame(true,0,0.4)==["run",3] and loop.facing==1)
	assert(game.suit_frame(true,0,0.2)==["run",3] and loop.cursor==-1)
	assert(game.suit_frame(true,0)==["run",0])
	assert(game.outfit_pose=="Run" and game.outfit_cycle==loop.playback)
	var walk:Dictionary = game.wardrobe.take()
	assert(walk.direction==2 and walk.action=="Walk")
	game.wardrobe.cache[walk.key] = [["walk",0],["walk",1],["walk",2]]
	game.wardrobe.pending = ""
	assert(game.suit_frame(true,0)==["walk",1] and loop.facing==2)
	game.pad.octant = 3
	assert(game.suit_frame(true,0,0.04)==["walk",2])
	assert(game.suit_frame(false,0,0.5)==["walk",2] and loop.cursor==2)
	game.free()
	print("PASS pending turn retains only the previous locomotion cycle")

static func check_actor_cues(root,Field,Services,sounds:Dictionary):
	var game = Field.new()
	var services = Services.new()
	root.add_child(game)
	root.add_child(services)
	services.speakers.voice.bind(sounds)
	check_reuse(game,services)
	check_cycles(game.leader_action.cycle)
	game.leader_action.reset()
	game.online = true
	game.suit = {"Head":"h","Armor":"a","Rider":"","Weapon":"sword","Mantle":""}
	game.visuals = {"cues":{"female":{"FreeAttack":{"SoundName":"sm001"}},"male":{}}}
	game.female = true
	game.leader_action.play("NormalAttack",2,0.8,2)
	game.state = {"action":"FreeNormalStand","fraction":0.5,"cue":""}
	game.display[5] = 0
	game.display[6] = 0
	game.display[1] = 35
	assert(not game.suit_frame(false,0.5))
	game.apply_outfit_voice()
	services.audio(game.state,false)
	assert(not services.speakers.voice.playing)
	var job:Dictionary = game.wardrobe.take()
	var atlas := ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))
	var sprite:WeakRef = weakref(atlas)
	# Layer rules use the low byte of each track's frame number. A missing
	# piece in a matching rule falls back to the default direction.
	game.wardrobe.complete(job,{"action":"FreeAttack","parts":{
		"Armor":{"image":atlas,"frames":{1:{5:[]},2:{5:[]}}},
		"Helm":{"image":atlas,"frames":{257:{1:[]},260:{1:[]}}}},
		"order":{"DEFAULT":{"Dirs":{"2":[5.0,1.0]}},"FreeAttack":{"Layers":{"1":[1.0,5.0],"4":[5.0]},"Dirs":{"2":[5.0,1.0]}}}})
	atlas = null
	var frame:Array = game.suit_frame(false,0.5)
	assert(frame[0][3]==1 and frame[1][3]==5)
	game.apply_outfit_voice()
	services.audio(game.state,false)
	assert(services.speakers.voice.playing and services.speakers.voice.cycle==1)
	services.speakers.voice.stop()
	game.state.fraction = 1.2
	game.leader_action.advance(0.2,true,false,false,false,2,0)
	assert(game.suit_frame(false,1.2)[0][3]==5)
	game.apply_outfit_voice()
	services.audio(game.state,false)
	assert(not services.speakers.voice.playing)
	game.leader_action.advance(0.2,true,false,false,false,2,0)
	game.suit_frame(false,1.2)
	game.apply_outfit_voice()
	services.audio(game.state,false)
	assert(services.speakers.voice.playing and services.speakers.voice.cycle==2)
	game.update_player({"peer":11,"spawn":Vector2.ZERO,"sex":1,"name":"P","speed":10,"hp":100,"direction":2})
	game.players[11].skin = game.suit
	game.players[11].combat_pose.play("NormalAttack",2,0.8,2)
	var area := Rect2(-20,-20,40,40)
	game.state.players = game.advance_players(0,Vector2.ZERO,area)
	game.state.display = game.display
	services.audio(game.state,false)
	var source = services.speakers.units.live[11].source
	assert(source.playing and source.stream==sounds.sm001 and is_equal_approx(source.volume_linear,0.35))
	source.stop()
	for step in [1,2]:
		game.state.players = game.advance_players(0.2,Vector2.ZERO,area)
		services.audio(game.state,false)
		assert(source.playing==(step==2))
	game.display[6] = 1
	game.state.players = game.advance_players(0,Vector2.ZERO,area)
	services.audio(game.state,false)
	assert(not source.playing and not services.speakers.units.live)
	game.display[6] = 0
	game.state.players = game.advance_players(0,Vector2.ZERO,area)
	services.audio(game.state,false)
	assert(services.speakers.units.live[11].source.playing)
	# Interrupt with an unloaded damage animation. The previous model can
	# remain visible while waiting but its sound must not start again.
	game.players[11].combat_pose.play("Magic",2,0.7)
	game.state.players = game.advance_players(0,Vector2.ZERO,area)
	services.audio(game.state,false)
	assert(not services.speakers.units.live and game.wardrobe.pending and game.state.players.size()==1)
	game.update_player({"peer":11,"leave":true})
	game.state.players.clear()
	game.wardrobe.reset()
	assert(sprite.get_ref())
	frame = []
	assert(not sprite.get_ref())
	services.free()
	game.free()
	print("PASS character layers, atlas lifetime, attack cycle voices and peer visibility")

static func check_cycles(loop):
	# Standing resets the index. A direction or stride change continues
	# immediately from that same index instead of seeking by elapsed time.
	assert(loop.sample(0.0,"idle",0,8,1.0,false)==0)
	assert(loop.sample(0.125,"idle",0,8,1.0,false)==1)
	assert(loop.sample(0.0,"run",0,6,0.6,true)==2 and not loop.audible)
	assert(loop.sample(0.0,"run",1,6,0.6,true)==3)
	assert(loop.sample(0.0,"walk",1,6,0.6,true)==4)
	assert(loop.sample(0.099,"walk",1,6,0.6,true)==4)
	assert(loop.sample(5.0,"walk",1,6,0.6,true)==5)
	var playback:int = loop.playback
	assert(loop.sample(0.1,"walk",1,6,0.6,true)==5 and loop.cursor==-1)
	assert(loop.sample(0.0,"walk",1,6,0.6,true)==0)
	assert(loop.playback==playback+1 and loop.audible)
	# A shorter action cannot index a sprite outside its own sheet.
	loop.interrupt(11)
	assert(loop.sample(0.0,"dash",3,4,0.4,true)==3 and not loop.audible)
	assert(loop.sample(0.0,"dash",3,4,0.4,true)==0 and loop.audible)
	assert(loop.sample(0.0,"idle",3,9,1.0,false)==0)
	assert(loop.sample(0.0,"run",3,8,0.8,true)==1)
	assert(loop.sample(0.01,"run",3,8,0.4,true)==2)
	assert(loop.sample(0.049,"run",3,8,0.4,true)==2)
	assert(loop.sample(0.001,"run",3,8,0.4,true)==3)
	print("PASS role movement continuation, speed update, repeat yield, playback and slow tick")

static func check_sounds(archive:ZIPReader,Library,Presentation) -> Dictionary:
	var start := Engine.get_process_frames()
	var native:Dictionary = Library.new(false,false).load_sounds(archive)
	assert(start==Engine.get_process_frames() and native.has("click"))
	var browser:Dictionary = await Library.new(true,false).load_sounds(archive)
	assert(Engine.get_process_frames()>start and native.size()==browser.size())
	for key in native:
		assert(browser[key].mix_rate==native[key].mix_rate and browser[key].data==native[key].data)
	var sets:Dictionary = JSON.parse_string(archive.read_file("visuals.json").get_string_from_utf8()).cues
	var named := {}
	for female in [false,true]:
		var entries:Dictionary = sets.female if female else sets.male
		assert(entries.size()==52)
		for pose in entries:
			var sound:String = Presentation.voice(sets,female,pose)
			assert(sound==entries[pose].SoundName)
			if female:
				assert(Presentation.voice(sets,true,"Female-"+pose)==sound)
			if sound and not native.has(sound):
				assert(pose=="RidePuncture" and sound=="sb004")
			elif sound:
				named[sound] = true
		assert(not Presentation.voice(sets,female,"unknown"))
	assert(named.size()==native.size()-1)
	print("PASS character sound sync and deferred decode match, both sexes, absent mounted clip")
	return native

# An actor may leave and respawn with the identical clip and cycle before
# the mixer sees an empty frame. Its successor owns the new playback.
static func check_reuse(game,services):
	game.local_actor = 10
	game.state = {"action":"Run","fraction":0.1,"cue":"sm001",
		"players":[{"id":11,"sound":"sm001","playback":"Run/1"}]}
	var session := {"local_id":10,"role_extra":{},"nearby":{11:{}},"bot_headers":{}}
	game.background.update(session,false,0)
	services.audio(game.render({}),false)
	var source = services.speakers.units.live[11].source
	assert(source.playing and services.speakers.voice.playing)
	source.stop()
	services.speakers.voice.stop()
	services.audio(game.render({}),false)
	assert(not source.playing and not services.speakers.voice.playing)
	game.background.remove(11)
	game.background.update(session,false,1)
	services.audio(game.render({}),false)
	assert(services.speakers.units.live[11].source.playing and not services.speakers.voice.playing)
	game.background.remove(10)
	game.background.update(session,false,2)
	services.audio(game.render({}),false)
	assert(services.speakers.voice.playing)
	var last = services.speakers.units.live[11].source
	services.audio(game.render({}),true)
	assert(last.stream==null and not last.playing and services.speakers.voice.stream==null)
	game.background.reset()
	print("PASS same-frame actor audio replacement and detached streams")
