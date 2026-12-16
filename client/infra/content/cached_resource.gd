extends RefCounted

const BLOCK := 256*1024
const Codec = preload("res://infra/content/legacy_bundle.gd")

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
	var mode := str(ProjectSettings.get_setting("ktmcore/resource_blocks","script"))
	var decoder = Codec.new() if mode!="native" else null
	var bridge:RefCounted
	if mode!="script":
		if not ClassDB.class_exists(&"KtmResourceBlock"):
			push_error("KTM_RESOURCE missing extension")
			return []
		bridge = ClassDB.instantiate(&"KtmResourceBlock")
	var opened:bool = bridge.open(bytes,key) if bridge else false
	if decoder:
		var ok:bool = decoder.open(bytes,key)
		if bridge and ok!=opened:
			push_error("KTM_RESOURCE mismatch open")
		opened = ok
	if not opened:
		return []
	bytes = PackedByteArray()
	var previous := 0
	while true:
		var state:int = bridge.step(BLOCK) if bridge else ERR_INVALID_PARAMETER
		var cursor:int = bridge.operations() if bridge else 0
		if decoder:
			var expected:int = decoder.step(BLOCK)
			if bridge and (expected!=state or cursor!=decoder.cursor):
				push_error("KTM_RESOURCE mismatch slice")
			state = expected
			cursor = decoder.cursor
		# The original iterator also yields on an exact final slice.
		if cursor-previous==BLOCK:
			await clock.process_frame
		previous = cursor
		if state==OK:
			if not decoder:
				return [bridge.bytes()]
			if bridge and decoder.block!=bridge.bytes():
				push_error("KTM_RESOURCE mismatch output")
			return [decoder.block]
		if state!=ERR_BUSY:
			return []
	return []
