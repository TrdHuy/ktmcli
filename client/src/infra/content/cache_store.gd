extends RefCounted
const Digest = preload("resource_digest.gd")
const ROOT := "user://content/"
const INDEX := ROOT+"active.json"

# Older clients named packs with the spelling used by the catalog.
# Resolve those aliases once, before workers start reading the store.
var _aliases := {}

func _init():
	DirAccess.make_dir_recursive_absolute(ROOT)
	var directory := DirAccess.open(ROOT)
	if directory and directory.list_dir_begin()==OK:
		var name := directory.get_next()
		while name:
			if not directory.current_is_dir() and name.length()==68 and name.ends_with(".zip"):
				var digest := name.left(64)
				var key := digest.to_lower()
				if key!=digest and Digest.valid(digest) and not FileAccess.file_exists(ROOT+key+".zip"):
					_aliases[key] = name
			name = directory.get_next()
		directory.list_dir_end()

func previous():
	var local := preload("resource_request.gd").cached(INDEX,65536)
	return preload("catalog.gd").decode(local[0]) if local else null

# regions/ui.json của lần chạy trước, để màn mở đầu tìm được gói hình đã tải.
const KIT := ROOT+"ui.json"

func kit():
	var local := preload("resource_request.gd").cached(KIT,65536)
	return JSON.parse_string(local[0].get_string_from_utf8()) if local else null

func keep_kit(bytes:PackedByteArray):
	var output := FileAccess.open(KIT,FileAccess.WRITE)
	if output:
		output.store_buffer(bytes)

func path(item:Dictionary) -> String:
	var key:String = item.sha256.to_lower()
	return ROOT+_aliases.get(key,key+".zip")

func verified(file:String,item:Dictionary) -> bool:
	return preload("bundle_index.gd").matches(file,item.sha256,int(item.size))

func activate(doc:Dictionary) -> bool:
	var temp := INDEX+".part"
	var output := FileAccess.open(temp,FileAccess.WRITE)
	if not output:
		return false
	var data := JSON.stringify(doc)
	output.store_string(data)
	output.close()
	return FileAccess.get_file_as_string(temp)==data and DirAccess.rename_absolute(temp,INDEX)==OK
