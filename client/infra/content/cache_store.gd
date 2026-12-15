extends RefCounted
const ROOT := "user://content/"
const INDEX := ROOT+"active.json"

func _init():
	DirAccess.make_dir_recursive_absolute(ROOT)

func previous():
	var local := preload("res://infra/content/resource_request.gd").cached(INDEX,65536)
	return JSON.parse_string(local[0].get_string_from_utf8()) if local else null

func path(item:Dictionary) -> String:
	return ROOT+item.sha256+".zip"

func verified(file:String,item:Dictionary) -> bool:
	if not FileAccess.file_exists(file):
		return false
	var stream := FileAccess.open(file,FileAccess.READ)
	if not stream or stream.get_length()!=int(item.size):
		return false
	stream.close()
	return FileAccess.get_sha256(file)==item.sha256

func activate(doc:Dictionary) -> bool:
	var temp := INDEX+".part"
	var output := FileAccess.open(temp,FileAccess.WRITE)
	if not output:
		return false
	var data := JSON.stringify(doc)
	output.store_string(data)
	output.close()
	return FileAccess.get_file_as_string(temp)==data and DirAccess.rename_absolute(temp,INDEX)==OK
