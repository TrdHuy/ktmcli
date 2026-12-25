extends SceneTree

const Recording = preload("res://src/infra/content/wave_data.gd")

func _initialize():
	var folder := OS.get_environment("AUDIO_TEMP")
	if folder.is_empty() or not OS.get_user_data_dir().begins_with(folder+"/"):
		quit(2)
		return
	check()
	quit()

func check():
	assert(Recording.timestamp(1704067200007)=="240101-000000-007.wav")
	var test := PackedFloat32Array([0.0,0.125,-0.125,1.0,-1.0])
	for bad in ["","/outside","../outside","user://nested","a/../../b","folder\\bad"]:
		assert(Recording.save_recording(test,44100,1,bad)=="")
	var path := Recording.save_recording(test,44100)
	assert(path.begins_with("user://recordings/") and path.ends_with(".wav"))
	var result := Recording.load_recording(path)
	assert(result.rate==44100 and result.frames==5)
	assert(result.samples==PackedFloat32Array([0,4096.0/32767,-4096.0/32767,1,-1]))
	assert(Recording.load_recording(path.replace("recordings/","recordings/../recordings/")).is_empty())
	assert(Recording.load_recording("res://../other.wav").is_empty())
	assert(Recording.load_recording(ProjectSettings.globalize_path(path)).is_empty())
	assert(Recording.load_recording("user://recordings/missing.wav").is_empty())
	var other := Recording.save_recording(test,32000,1,"example/sub")
	assert(Recording.load_recording(other).rate==32000)
	var dir := DirAccess.open("user://")
	if OS.has_feature("linux"):
		assert(dir.create_link(ProjectSettings.globalize_path("user://recordings"),"linked")==OK)
		assert(Recording.load_recording(path.replace("recordings/","linked/")).is_empty())
		assert(Recording.save_recording(test,44100,1,"linked")=="")
	print("PASS WAV file round trip in isolated storage")
