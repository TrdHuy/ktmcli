extends SceneTree

const Paths = preload("res://src/infra/content/legacy_paths.gd")

func _initialize():
	var rows = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	assert(rows.size()==66)
	for row in rows:
		var paths := Paths.new(row[0],row[1],row[2],row[3])
		var name:String = row[4]
		var output := [paths.persistent(name),paths.location(name),paths.disk(name),paths.packaged(name),
			paths.resolve(name),paths.resolve(name,true)]
		if output!=row.slice(5):
			push_error(str([row,output]))
			quit(1)
			return
	print("PASS 66 legacy path cases")
	quit()
