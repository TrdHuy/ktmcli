extends RefCounted
const Buffers = preload("res://infra/content/browser_buffers.gd")

# Keep compressed WebP data for the moving window, not sixty GPU textures.
var slots := []
var packed := {}
var pending := []
var failed := 0
# A new view can reuse the same archive during re-entry.
var generation := 0

# Only one offscreen image can be in flight. ZIPReader and GPU resources
# stay on the main thread. The worker owns its image until it is joined.
var warming := 0
var worker := -1
var decoded:Image

func begin(archive:ZIPReader,id:int):
	if warming or failed:
		return
	var data := read(archive,id)
	if data.is_empty():
		return
	decoded = Image.new()
	warming = id
	worker = WorkerThreadPool.add_task(decoded.load_webp_from_buffer.bind(data))

func finish() -> Image:
	var error := WorkerThreadPool.wait_for_task_completion(worker)
	var result := decoded
	if error!=OK or result.is_empty():
		failed = warming
		result = null
	decoded = null
	worker = -1
	warming = 0
	return result

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE and worker>=0:
		WorkerThreadPool.wait_for_task_completion(worker)

func clear():
	generation += 1
	if warming:
		finish()
	slots = []
	pending.clear()
	packed.clear()
	failed = 0

static func percent(done:int,total:int) -> int:
	return 20+floori(75.0*done/total)

func focus(window:Array):
	if is_same(slots,window):
		return
	slots = window
	pending.clear()
	var retained := {}
	for id in slots:
		if id<1:
			continue
		if packed.has(id):
			retained[id] = packed[id]
		else:
			pending.append(id)
	packed = retained

# map_packs.py emits single-frame 2048x2048 RGB WebP tiles. The archive
# SHA-256 is checked by the package store before the loader opens it.
static func valid(data:PackedByteArray) -> bool:
	if data.size()<30 or data.decode_u32(4)+8!=data.size():
		return false
	if data.slice(0,4).get_string_from_ascii()!="RIFF" or data.slice(8,16).get_string_from_ascii()!="WEBPVP8 ":
		return false
	var size := data.decode_u32(16)
	# The VP8 keyframe starts with a three-byte tag and 9D 01 2A sync code.
	return size>10 and 20+size+(size&1)==data.size() and (data[20]&1)==0 \
		and data[23]==0x9d and data[24]==1 and data[25]==0x2a \
		and (data.decode_u16(26)&0x3fff)==2048 and (data.decode_u16(28)&0x3fff)==2048

func read(archive:ZIPReader,id:int) -> PackedByteArray:
	if packed.has(id):
		return packed[id]
	var file := "t%d.webp"%id
	var retained := 0
	if Buffers.enabled:
		for key in packed:
			retained += packed[key].size()
	var data := Buffers.read(archive,file,retained,true) if archive.file_exists(file) else PackedByteArray()
	if not valid(data):
		failed = id
		return PackedByteArray()
	if slots.has(id):
		packed[id] = data
	return data

func prefetch(archive:ZIPReader):
	# The camera may overtake background reads. Visible tiles use read()
	# directly, so drawing never waits for this queue to drain.
	if pending:
		read(archive,pending.pop_front())

func decode(archive:ZIPReader,id:int) -> Image:
	var data := read(archive,id)
	var image := Image.new()
	if data.is_empty() or image.load_webp_from_buffer(data)!=OK:
		failed = id
		return null
	return image
