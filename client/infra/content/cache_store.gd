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
	return preload("res://infra/content/bundle_index.gd").matches(file,item.sha256,int(item.size))

func activate(doc:Dictionary) -> bool:
	var temp := INDEX+".part"
	var output := FileAccess.open(temp,FileAccess.WRITE)
	if not output:
		return false
	var data := JSON.stringify(doc)
	output.store_string(data)
	output.close()
	return FileAccess.get_file_as_string(temp)==data and DirAccess.rename_absolute(temp,INDEX)==OK
