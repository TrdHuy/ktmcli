extends RefCounted
const Buffers = preload("res://infra/content/browser_buffers.gd")

# Only the browser player splits uncached local animation loads across frames.
# Downloads remain asynchronous on every platform.
var deferred:bool

func _init(web:=OS.has_feature("web"),editor:=OS.has_feature("editor")):
	deferred = web and not editor

func action(table:Dictionary,weapon:String,pose:String,mounted:bool) -> String:
	var row = table.get(weapon)
	if not row is Dictionary:
		return ""
	var mode = row.get("ride" if mounted else "normal")
	if not mode is Dictionary:
		return ""
	var name = mode.get(pose)
	if not name is String or not name.is_valid_identifier() or name.length()>64:
		return ""
	return name

# The small voice bank is shipped in the world archive. Decode it before
# publishing the world, so a newly visible sprite can sound on frame zero.
func load_sounds(archive:ZIPReader) -> Dictionary:
	var clips := {}
	var deadline := 0
	for entry in archive.get_files():
		if not entry.begins_with("voice-") or not entry.ends_with(".wav"):
			continue
		# Give the browser time to present the loading screen. Fast batches
		# share a frame instead of incurring one frame per voice.
		if deferred and Time.get_ticks_usec()>=deadline:
			await Engine.get_main_loop().process_frame
			deadline = Time.get_ticks_usec()+2000
		var name := entry.trim_prefix("voice-").trim_suffix(".wav")
		var audio := preload("res://infra/content/pcm.gd").stream(Buffers.read(archive,entry))
		if audio==null or audio.get_length()<=0:
			return {}
		clips[name] = audio
	return clips
