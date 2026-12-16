extends Node

const Sync = preload("res://infra/content/browser_storage.gd")
const Probe = preload("res://infra/browser_observation.gd")
const PATH := "user://content/reload.bin"

var completed := []

func store(index:int):
	var saved := await Sync.flush(get_tree())
	completed.append([index,saved])

func _ready():
	var observer := Probe.new()
	assert(Probe.available())
	observer.publish("boot",["login"],false,Vector2.ZERO,"guest",{})
	var warm := FileAccess.file_exists(PATH)
	if warm:
		assert(FileAccess.get_file_as_string(PATH)=="persistent-qa")
	else:
		assert(DirAccess.make_dir_recursive_absolute("user://content")==OK)
		var file := FileAccess.open(PATH,FileAccess.WRITE)
		file.store_string("persistent-qa")
		file.close()
	for i in 3:
		store(i)
	while completed.size()<3:
		await get_tree().process_frame
	var saved:bool = completed[0][1]
	for i in 3:
		assert(completed.has([i,saved]))
	var stage := "warm" if warm else "cold"
	var role := {1:14,2:"Thử",12:6,7:42,41:21,9:4455667788,27:[{2:11,9:4,3:-1}],43:"hidden"}
	observer.publish(stage if saved else "failed",["role-select","dialog"],true,Vector2(7800,3400),"playing",role)
