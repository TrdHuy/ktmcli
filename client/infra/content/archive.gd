extends RefCounted
const Buffers = preload("res://infra/content/browser_buffers.gd")

# Archives come from verified packs. Only extract to a new staging directory.
const SLICE := 256*1024
var reader := ZIPReader.new()
var names := []
var root := ""
var current:FileAccess
var bytes := PackedByteArray()
var offset := 0
var index := 0
var failed := false
var done := false

static func clean(name:String) -> String:
	var relative := name.replace("\\","/")
	if relative.ends_with("/"):
		relative = relative.left(-1)
	if relative.is_empty() or ":" in relative:
		return ""
	for part in relative.split("/"):
		if part in ["",".",".."] or part.ends_with(" ") or part.ends_with("."):
			return ""
	return relative

func start_verified(path:String,destination:String,digest:String) -> bool:
	if digest.length()!=64 or FileAccess.get_sha256(path)!=digest.to_lower():
		return false
	return start(path,destination)

# Read only the directory. Startup keeps the verified ZIP intact for lazy use.
static func readable(path:String) -> bool:
	var archive := new()
	if not archive.open_directory(path):
		return false
	archive.reader.close()
	return not archive.names.is_empty()

func open_directory(path:String) -> bool:
	if Buffers.open(reader,path)!=OK:
		return false
	names.clear()
	var seen := {}
	for name in reader.get_files():
		var key := clean(name)
		if key.is_empty() or seen.has(key.to_lower()):
			reader.close()
			return false
		seen[key.to_lower()] = true
		if not name.ends_with("/") and not name.ends_with("\\"):
			names.append(name)
	return true

func start(path:String,destination:String) -> bool:
	if not root.is_empty() or DirAccess.dir_exists_absolute(destination) or not open_directory(path):
		return false
	if DirAccess.make_dir_recursive_absolute(destination)!=OK:
		reader.close()
		return false
	root = destination
	return true

func finish(error:bool) -> bool:
	if current:
		current.close()
		current = null
	reader.close()
	bytes.clear()
	done = true
	failed = error
	return false

func step() -> bool:
	if done or root.is_empty():
		return false
	var budget := SLICE
	while budget>0:
		if not current:
			if index>=names.size():
				return finish(false)
			var name:String = names[index]
			index += 1
			var target := root.path_join(clean(name))
			if DirAccess.make_dir_recursive_absolute(target.get_base_dir())!=OK:
				return finish(true)
			current = FileAccess.open(target,FileAccess.WRITE)
			if not current:
				return finish(true)
			bytes = Buffers.read(reader,name)
			offset = 0
		var count := mini(budget,bytes.size()-offset)
		if count>0 and not current.store_buffer(bytes.slice(offset,offset+count)):
			return finish(true)
		offset += count
		budget -= count
		if offset==bytes.size():
			current.close()
			current = null
			bytes.clear()
	return true

func extract(path:String,destination:String) -> bool:
	if not start(path,destination):
		return false
	while step():
		pass
	return not failed

static func compress(folder:String,path:String,base:String="") -> Dictionary:
	var prefix := ""
	if base:
		var root_path := base.simplify_path().trim_suffix("/")
		var input_path := folder.simplify_path().trim_suffix("/")
		if input_path!=root_path:
			if not input_path.begins_with(root_path+"/"):
				return {}
			prefix = input_path.trim_prefix(root_path+"/")+"/"
			if clean(prefix).is_empty():
				return {}
	var zip := ZIPPacker.new()
	zip.compression_level = 9
	if zip.open(path)!=OK:
		return {}
	var ok := append(zip,folder,prefix)
	if zip.close()!=OK or not ok:
		return {}
	var output := FileAccess.open(path,FileAccess.READ)
	if not output:
		return {}
	return {"md5":FileAccess.get_md5(path),"size":output.get_length()}

static func append(zip:ZIPPacker,folder:String,prefix:String) -> bool:
	var dir := DirAccess.open(folder)
	if not dir:
		return false
	for child in dir.get_directories():
		if dir.is_link(child) or not append(zip,folder.path_join(child),prefix+child+"/"):
			return false
	for name in dir.get_files():
		if not name.ends_with(".unity3d"):
			continue
		if dir.is_link(name) or zip.start_file(prefix+name)!=OK:
			return false
		var input := FileAccess.open(folder.path_join(name),FileAccess.READ)
		if not input:
			return false
		while input.get_position()<input.get_length():
			var block := input.get_buffer(32768)
			if block.is_empty() or zip.write_file(block)!=OK:
				return false
		if zip.close_file()!=OK:
			return false
	return true
