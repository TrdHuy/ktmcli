extends RefCounted
const Digest = preload("res://infra/content/resource_digest.gd")
const Buffers = preload("res://infra/content/browser_buffers.gd")

const PATH := "user://content/bootstrap/loading.png"
const LIMIT := 64 * 1024 * 1024
const LEGACY := "download_back.png"

static func native_cache() -> bool:
	return OS.get_name() in ["Android","Windows"]

static func valid(item) -> bool:
	if not item is Dictionary or item.get("url")!="loading.png":
		return false
	var size = item.get("size")
	if typeof(size) not in [TYPE_INT,TYPE_FLOAT] or size!=int(size) or size<=0 or size>LIMIT:
		return false
	for field in ["sha256","md5"]:
		var digest = item.get(field)
		if not Digest.valid(digest,64 if field=="sha256" else 32):
			return false
	return true

# Loading art can be released independently from the required ZIPs.
static func changed(previous,item) -> bool:
	if not previous is Dictionary or not valid(previous.get("loading")) or not valid(item):
		return true
	return previous.loading.md5.to_lower()!=item.md5.to_lower()

static func decode(bytes:PackedByteArray) -> Texture2D:
	if bytes.size()<8 or bytes.slice(0,8).hex_encode()!="89504e470d0a1a0a":
		return null
	var image := Image.new()
	if image.load_png_from_buffer(bytes)!=OK:
		return null
	return ImageTexture.create_from_image(image)

static func embedded(path:String) -> PackedByteArray:
	var archive := ZIPReader.new()
	var bytes := PackedByteArray()
	if FileAccess.file_exists(path) and Buffers.open(archive,path)==OK:
		if archive.file_exists(LEGACY):
			bytes = Buffers.read(archive,LEGACY)
		archive.close()
	return bytes

static func matches(bytes:PackedByteArray,item:Dictionary) -> bool:
	if not valid(item) or bytes.size()!=int(item.size):
		return false
	for field in ["sha256","md5"]:
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256 if field=="sha256" else HashingContext.HASH_MD5)
		hash.update(bytes)
		if hash.finish().hex_encode()!=item[field].to_lower():
			return false
	return true

# Keep the previous verified image until both decoding and writing succeed.
static func save(item:Dictionary,bytes:PackedByteArray) -> Texture2D:
	if not matches(bytes,item):
		return null
	var image := decode(bytes)
	if not image or DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())!=OK:
		return null
	var part := PATH+".part"
	var file := FileAccess.open(part,FileAccess.WRITE)
	if not file:
		return null
	var ok := file.store_buffer(bytes)
	file.close()
	if ok and FileAccess.get_sha256(part)==item.sha256.to_lower() and DirAccess.rename_absolute(part,PATH)==OK:
		return image
	DirAccess.remove_absolute(part)
	return null

# A previous world pack remains immutable. Copy only its matching PNG.
static func try_use(item:Dictionary,legacy:String) -> Texture2D:
	if FileAccess.file_exists(PATH):
		var bytes := FileAccess.get_file_as_bytes(PATH)
		if matches(bytes,item):
			return decode(bytes)
	if not legacy.is_empty():
		return save(item,embedded(legacy))
	return null
