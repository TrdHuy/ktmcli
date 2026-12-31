extends "background_jobs.gd".Job
# Mép dưới của phần nhìn thấy trong một gói hình, thấp nhất trong mọi khung, tính từ điểm đặt như số thứ sáu của khung. Khung hình còn chừa
# chỗ cho quầng sáng nhạt dần, nên đáy khung thấp hơn đáy hình người chơi thấy. Điểm mờ hơn một phần tư coi như không thấy.
# Giải nén và quét ở luồng nền. Mọi biến đều khai kiểu, vì sao thì xem layer_reading.gd.
const Jobs = preload("background_jobs.gd")
const SEEN := 64

var path := ""
var boxes:Array[Rect2i] = []                                 # chỗ của từng khung trong tấm hình
var tops := PackedInt32Array()                               # số thứ sáu của từng khung
var low := 0
var found := false

func execute():
	var image := picture()
	if not image:
		return
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	var width := image.get_width()
	for index:int in boxes.size():
		var box := boxes[index]
		var height := last_row(pixels,width,box)
		if height>0 and (not found or tops[index]+height>low):
			low = tops[index]+height
			found = true

func picture() -> Image:
	var zip := ZIPReader.new()
	if zip.open(path)!=OK:
		return null
	var image := Image.new()
	var error := OK
	if zip.file_exists("clip.astc"):
		var data := zip.read_file("clip.astc")
		image = Image.create_from_data(data.decode_u16(7),data.decode_u16(10),false,Image.FORMAT_ASTC_4x4,data.slice(16))
		error = image.decompress() as Error
	elif zip.file_exists("clip.webp"):
		error = image.load_webp_from_buffer(zip.read_file("clip.webp"))
	else:
		error = image.load_png_from_buffer(zip.read_file("clip.png"))
	zip.close()
	return image if error==OK else null

# Số hàng tính từ đỉnh khung tới hết hàng cuối còn nhìn thấy, 0 khi cả khung mờ.
static func last_row(pixels:PackedByteArray,width:int,box:Rect2i) -> int:
	for y:int in range(box.end.y-1,box.position.y-1,-1):
		for x:int in range(box.position.x,box.end.x):
			if pixels[(y*width+x)*4+3]>=SEEN:
				return y-box.position.y+1
	return 0

# null khi không đọc được hình.
static func measure(file:String,frames:Array):
	var work := new()
	work.path = file
	for box in frames:
		work.boxes.append(Rect2i(box[0],box[1],box[2],box[3]))
		work.tops.append(int(box[5]))
	await Jobs.run(work)
	return work.low if work.found else null
