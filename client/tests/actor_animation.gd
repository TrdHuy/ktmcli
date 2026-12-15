extends RefCounted

static func run(root,Library,Updater,Field,Services):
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
	assert(field.state.cue=="gallop" and field.state.voice_pose=="RideRun")
	var services = Services.new()
	root.add_child(services)
	services.audio(field.state,false)
	assert(services.voice.pose=="RideRun")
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
	assert(not services.voice.pose)
	field.free()
	services.free()
	print("PASS character action modes, invalid names, retired browser loads and mounted voice")
