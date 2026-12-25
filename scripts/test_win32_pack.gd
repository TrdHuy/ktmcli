extends SceneTree

func _initialize():
	var path := OS.get_cmdline_user_args()[0]
	assert(ProjectSettings.load_resource_pack(path))
	for file in ["project.binary","app/main.gdc","app/main.tscn.remap","src/infra/network/driver/session.gdc"]:
		assert(FileAccess.file_exists("res://"+file))
	assert(not DirAccess.dir_exists_absolute("res://tests"))
	for file in ["app/check.gdc","src/infra/network/loopback.gdc"]:
		assert(not FileAccess.file_exists("res://"+file))
	print("PASS PCK includes scene and session, excludes QA scripts")
	quit()
