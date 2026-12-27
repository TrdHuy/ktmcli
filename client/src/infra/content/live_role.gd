# Dữ liệu nhân vật chuyển động trong gói `intro`: tranh, bản đồ chuyển động và số đo. Gói cũ không có thì trả rỗng.
extends RefCounted

const Buffers = preload("browser_buffers.gd")
const PARTS := ["body","charm","noise"]
const BOXES := {"frame":4,"body":4,"charm":4,"field":4,"grid":2,"center":2,"foot":2}

static func read(zip:ZIPReader,sex:int) -> Dictionary:
	var key := "role_intro_live_%d"%sex
	if not zip.file_exists(key+".json"):
		return {}
	var data = JSON.parse_string(Buffers.read(zip,key+".json").get_string_from_utf8())
	if not valid(data):
		return {}
	for part in PARTS:
		var image := Image.new()
		if image.load_png_from_buffer(Buffers.read(zip,"%s_%s.png"%[key,part]))!=OK:
			return {}
		data["image_"+part] = ImageTexture.create_from_image(image)
	# Hệ số sóng một và hai chu kỳ của thân, rồi của ngọc bội. Ngọc bội chỉ đổi theo chiều dọc nên lưới rộng bốn ô.
	var raw := Buffers.read(zip,key+".bin")
	var rows := int(data.grid[1])
	var widths := [int(data.grid[0]),int(data.grid[0]),4,4]
	if raw.size()!=(2*widths[0]+8)*rows*8:
		return {}
	var at := 0
	data.waves = []
	for width in widths:
		var length:int = width*rows*8
		data.waves.append(ImageTexture.create_from_image(Image.create_from_data(width,rows,false,Image.FORMAT_RGBAH,raw.slice(at,at+length))))
		at += length
	return data

static func valid(data) -> bool:
	if not data is Dictionary:
		return false
	for key in BOXES:
		var row = data.get(key)
		if not row is Array or row.size()!=BOXES[key] or not row.all(number):
			return false
	for key in ["reveal","loop","height","stand"]:
		if not number(data.get(key)) or data[key]<=0:
			return false
	if not number(data.get("base")) or data.frame[2]<=0 or data.frame[3]<=0:
		return false
	for key in ["body","charm","field"]:
		if data[key][2]<=data[key][0] or data[key][3]<=data[key][1]:
			return false
	return data.grid.all(func(size): return size==int(size) and size>=1 and size<=1024)

static func number(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT]
