extends HTTPRequest

# The application supplies the allowed digest. Never mount downloaded scripts.
const BASE := "http://127.0.0.1:41980/"
var source := ""

func acquire(digest:String) -> Dictionary:
	if digest.length()!=64 or not digest.is_valid_hex_number(false):
		return {}
	var path := "user://"+digest+".zip"
	source = "cache"
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=digest:
		source = "download"
		body_size_limit = 8388608
		timeout = 12
		if request(BASE+digest+".zip")!=OK:
			return {}
		var result:Array = await request_completed
		if result[0]!=RESULT_SUCCESS or result[1]!=200:
			return {}
		var temp := path+".part"
		var stream := FileAccess.open(temp,FileAccess.WRITE)
		if not stream:
			return {}
		stream.store_buffer(result[3])
		stream.close()
		if FileAccess.get_sha256(temp)!=digest:
			DirAccess.remove_absolute(temp)
			return {}
		if DirAccess.rename_absolute(temp,path)!=OK:
			return {}
	var archive := ZIPReader.new()
	if archive.open(path)!=OK:
		return {}
	var data = JSON.parse_string(archive.read_file("index.json").get_string_from_utf8())
	if not data is Dictionary or data.is_empty():
		return {}
	var sheets := {}
	for key in data:
		var clip:Dictionary = data[key]
		if clip.count<=0 or clip.period<=0 or clip.poses.size()!=8*clip.count:
			return {}
		var img := Image.new()
		if img.load_png_from_buffer(archive.read_file(key+".png"))!=OK:
			return {}
		sheets[key] = ImageTexture.create_from_image(img)
	archive.close()
	return {"clips":data,"sheets":sheets}
