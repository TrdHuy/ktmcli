extends RefCounted

# The unused recording export is separate from the one-byte chat protocol.
# Only save_recording writes a file. The game and voice chat use memory only.
static func mono16(samples:PackedFloat32Array,rate:int) -> PackedByteArray:
	return export16(samples,rate,1)

# Preserve the recording helper's historical per-frame header counts.
# Its stereo output has more bytes than declared and must not be used for assets.
static func export16(samples:PackedFloat32Array,rate:int,channels:int) -> PackedByteArray:
	if channels not in [1,2] or samples.size()%channels or samples.is_empty() or rate<8000 or rate>192000:
		return PackedByteArray()
	var raw := "RIFF    WAVEfmt ".to_ascii_buffer()
	raw.resize(44+2*samples.size())
	var declared := 2*samples.size()/channels
	raw.encode_u32(4,36+declared)
	raw.encode_u32(16,16)
	raw.encode_u16(20,1)
	raw.encode_u16(22,channels)
	raw.encode_u32(24,rate)
	raw.encode_u32(28,rate*2*channels)
	raw.encode_u16(32,2*channels)
	raw.encode_u16(34,16)
	raw.encode_u32(36,0x61746164)
	raw.encode_u32(40,declared)
	var product := PackedFloat32Array([0])
	for i in samples.size():
		product[0] = clampf(samples[i],-1,1)*32767
		raw.encode_s16(44+2*i,nearest_even(product[0]))
	return raw

# Dormant recorder import. It expects fmt immediately followed by data,
# unlike the chunk scanner used for browser music and sound effects.
static func read_recording(raw:PackedByteArray,name:="wav") -> Dictionary:
	if raw.size()<44 or raw.size()>64*1024*1024 or raw.decode_u16(20) not in [1,65534]:
		return {}
	var channels := raw.decode_u16(22)
	var rate := raw.decode_s32(24)
	var bits := raw.decode_u16(34)
	var start := 28+raw.decode_u32(16)
	if start<44 or start>raw.size() or channels not in [1,2] or rate<=0 or bits not in [8,16,24,32]:
		return {}
	var width := bits>>3
	var length := raw.decode_u32(start-4)
	if length==0 or length%width or length>raw.size()-start:
		return {}
	var frames := length/width
	var samples := PackedFloat32Array()
	# The original allocates one frame per converted sample, including stereo.
	# The unwritten second half of a two-channel clip remains silent.
	samples.resize(frames*channels)
	for i in frames:
		var p := start+i*width
		match bits:
			8:
				# Legacy behavior reads from byte zero, including RIFF.
				samples[i] = raw[i]/127.0
			16:
				samples[i] = raw.decode_s16(p)/32767.0
			24:
				samples[i] = (raw.decode_u16(p)+65536*raw.decode_s8(p+2))/8388608.0
			32:
				samples[i] = raw.decode_s32(p)/2147483648.0
	return {"name":name,"channels":channels,"rate":rate,"samples":samples,"frames":frames}

# This legacy estimate uses clip duration, not the WAV header. It was not
# used for encoding: the recording writer always emits 16-bit samples.
static func estimated_depth(frames:int,channels:int,rate:int) -> int:
	if frames<=0 or channels not in [1,2] or rate<=0:
		return 0
	var steps := PackedFloat32Array([float(frames)/rate])
	steps[0] = (frames*channels)*steps[0]
	steps[0] = steps[0]/rate
	var depth := nearest_even(steps[0])
	return depth if depth<=65535 else 0

static func nearest_even(value:float) -> int:
	var lower := floori(value)
	var fraction := value-lower
	if fraction>0.5 or (fraction==0.5 and lower%2!=0):
		lower += 1
	return lower

# Keep both packaged and private files inside their respective roots.
static func contained(root:String,relative:String) -> bool:
	var folder := root
	for part in relative.split("/"):
		if part in ["",".",".."] or part.contains("\\") or part.contains(":"):
			return false
		var dir := DirAccess.open(folder)
		if dir and dir.is_link(part):
			return false
		folder = folder.path_join(part)
	return true

static func load_recording(path:String) -> Dictionary:
	var root := "res://" if path.begins_with("res://") else "user://"
	if not path.begins_with(root) or path.get_extension().to_lower()!="wav":
		return {}
	if not contained(root,path.trim_prefix(root)):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if not file:
		return {}
	var length := file.get_length()
	var raw := file.get_buffer(length) if length>=44 and length<=64*1024*1024 else PackedByteArray()
	file.close()
	return read_recording(raw)

static func timestamp(milliseconds:int) -> String:
	var utc := Time.get_datetime_dict_from_unix_time(milliseconds/1000)
	return "%02d%02d%02d-%02d%02d%02d-%03d.wav"%[utc.year%100,utc.month,utc.day,utc.hour,utc.minute,utc.second,milliseconds%1000]

static func save_recording(samples:PackedFloat32Array,rate:int,channels:=1,directory:="recordings") -> String:
	if not contained("user://",directory):
		return ""
	var bytes := export16(samples,rate,channels)
	if bytes.is_empty():
		return ""
	var folder := "user://".path_join(directory)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return ""
	var name := timestamp(floori(Time.get_unix_time_from_system()*1000))
	var dir := DirAccess.open(folder)
	if not dir or dir.is_link(name) or dir.file_exists(name):
		return ""
	var path := folder.path_join(name)
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		return ""
	var saved := file.store_buffer(bytes)
	file.close()
	if not saved:
		dir.remove(name)
		return ""
	return path
