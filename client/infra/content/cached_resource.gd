extends RefCounted

const BLOCK := 256*1024

# Keep the same result shape as HTTP reads: [] for failure, [bytes] for success.
# Never interpret a missing file or a virtual filesystem path as a URL.
static func open(path:String,limit:int) -> FileAccess:
	if not path.begins_with("user://content/") or path.contains("\\") or path.simplify_path()!=path:
		return null
	var file := FileAccess.open(path,FileAccess.READ)
	if file and file.get_length()>limit:
		file.close()
		return null
	return file

static func read(path:String,limit:int,clock:SceneTree,key:=PackedByteArray()) -> Array:
	var file := open(path,limit)
	if not file:
		return []
	var size := file.get_length()
	var bytes := PackedByteArray()
	while bytes.size()<size:
		var remaining := size-bytes.size()
		var count := mini(BLOCK,remaining)
		var part := file.get_buffer(count)
		if part.size()!=count:
			file.close()
			return []
		if bytes.is_empty():
			bytes = part
		else:
			bytes.append_array(part)
		if bytes.size()<size:
			await clock.process_frame
	file.close()
	if key.is_empty():
		return [bytes]
	# The converted ZIPs never pass through this compatibility path.
	var bridge := KtmResourceBlock.new()
	if not bridge.open(bytes,key):
		return []
	bytes = PackedByteArray()
	var previous := 0
	while true:
		var state:int = bridge.step(BLOCK)
		var cursor:int = bridge.operations()
		# The original iterator also yields on an exact final slice.
		if cursor-previous==BLOCK:
			await clock.process_frame
		previous = cursor
		if state==OK:
			return [bridge.bytes()]
		if state!=ERR_BUSY:
			return []
	return []
