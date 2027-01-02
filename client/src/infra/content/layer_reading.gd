extends "background_jobs.gd".Job
# Đọc gói lớp của một map ở luồng nền: kiểm SHA, đọc effects.json, giải nén vật lay và hai ảnh nước.
# Mọi tham số và biến đều khai kiểu: Godot 4.7 có thể sập khi luồng nền làm phép toán trên giá trị không khai kiểu.
const Digest = preload("bundle_index.gd")
const Limits = preload("contract/map_layers.gd")
# Kênh R của mask.webp dưới mức này là nhiễu do nén, không phải nước (shader nước bắt đầu từ 0,02).
const DRY := 5

class Item:
	var kind := ""
	var file := ""
	var image:Image
	var box := Rect2()
	var foot := Vector2.ZERO
	var hinge := -1.0

var path := ""
var digest := ""
var size := 0
var check := true              # file có sẵn trong máy thì phải kiểm lại, file vừa tải thì đã kiểm
# false: chưa giải nén vật lay, bên gọi gọi decode() từng vật. Dùng cho bản web, nơi việc này chạy ngay trên luồng chính.
var whole := true

var verified := false
var reason := ""               # rỗng khi đọc được
var items:Array[Item] = []
var numbers := PackedInt32Array()                            # mã ô nền trong gói
var area := Rect2()
var mask:Image
var flow:Image
var flow_area := Rect2()
var cells:Array[Rect2] = []
var smoke := PackedVector2Array()
var lamps := PackedVector2Array()
var petals := PackedVector3Array()

func execute():
	verified = not check or Digest.matches(path,digest,size)
	if not verified:
		return
	var zip := ZIPReader.new()
	if zip.open(path)!=OK:
		reason = "broken"
		return
	reason = read(zip)
	zip.close()

func read(zip:ZIPReader) -> String:
	var parsed:Variant = JSON.parse_string(zip.read_file("effects.json").get_string_from_utf8()) if zip.file_exists("effects.json") else null
	if not parsed is Dictionary:
		return "broken"
	var doc:Dictionary = parsed
	if number(doc,"ban")!=float(Limits.FORMAT):
		return "format"
	for name:String in zip.get_files():
		var text := name.trim_prefix("t").trim_suffix(".webp")
		if text.is_valid_int() and name=="t"+text+".webp":
			numbers.append(text.to_int())
	var rows := list(doc,"lay")
	# Có vật mà không có ô nào đã bỏ nó thì vẽ ra hai lớp cây.
	if rows.is_empty() or numbers.is_empty() or not read_water(zip,doc):
		return "broken"
	return read_props(zip,rows)

func read_props(zip:ZIPReader,rows:Array) -> String:
	if rows.size()>Limits.MAX_PROPS:
		return "limit"
	var pixels := 0.0
	for value:Variant in rows:
		if not value is Dictionary:
			return "broken"
		var row:Dictionary = value
		for key:String in ["x","y","w","h","cx","cy"]:
			if not is_finite(number(row,key)):
				return "broken"
		if number(row,"w")<1.0 or number(row,"h")<1.0:
			return "broken"
		pixels += number(row,"w")*number(row,"h")
	if pixels>float(Limits.MAX_PIXELS):
		return "limit"
	for value:Variant in rows:
		var row:Dictionary = value
		var item := Item.new()
		item.kind = word(row,"loai")
		if item.kind=="che" and row.get("ro")==true:
			item.kind = "che_manh"
		item.file = word(row,"f")+".webp"
		var span := Vector2(number(row,"w"),number(row,"h"))
		if item.kind.is_empty() or not zip.file_exists(item.file):
			return "broken"
		item.box = Rect2(Vector2(number(row,"x"),area.size.y-number(row,"y")-span.y),span)
		item.foot = Vector2(number(row,"cx"),area.size.y-number(row,"cy"))
		var hinge := number(row,"dinh")
		if is_finite(hinge):
			item.hinge = hinge
		if whole and not decode(zip,item):
			return "broken"
		items.append(item)
	return ""

static func decode(zip:ZIPReader,item:Item) -> bool:
	var image := picture(zip,item.file)
	if image==null or Vector2(image.get_size())!=item.box.size:
		return false
	if image.get_format()!=Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	# Chỗ trong suốt của WebP gần như đen. Không sửa thì thu nhỏ hay lệch nửa điểm ảnh sẽ ra viền tối quanh tán.
	image.fix_alpha_edges()
	image.generate_mipmaps()
	item.image = image
	return true

func read_water(zip:ZIPReader,doc:Dictionary) -> bool:
	mask = picture(zip,"mask.webp")
	var ratio := number(doc,"ti_le")
	if mask==null or not ratio>=1.0:
		return false
	area = Rect2(Vector2.ZERO,Vector2(mask.get_size())*ratio)
	for spot:PackedFloat64Array in spots(doc,"khoi",2):
		smoke.append(Vector2(spot[0],area.size.y-spot[1]))
	for spot:PackedFloat64Array in spots(doc,"den",2):
		lamps.append(Vector2(spot[0],area.size.y-spot[1]))
	for spot:PackedFloat64Array in spots(doc,"hoa",3):
		petals.append(Vector3(spot[0],area.size.y-spot[1],spot[2]))
	var red := mask.duplicate() as Image
	red.convert(Image.FORMAT_R8)
	var side := number(doc,"o")
	if not side>=ratio:
		return spots(doc,"o_dong",2).is_empty()
	for spot:PackedFloat64Array in spots(doc,"o_dong",2):
		var corner := Vector2(spot[0],spot[1])*side
		var part := Rect2i(Vector2i((corner/ratio).floor()),Vector2i.ONE*ceili(side/ratio)).intersection(Rect2i(Vector2i.ZERO,red.get_size()))
		if part.has_area() and wet(red.get_region(part).get_data()):
			cells.append(Rect2(corner.x,area.size.y-corner.y-side,side,side))
	mask.convert(Image.FORMAT_RG8)
	return cells.is_empty() or read_flow(zip,floats(list(doc,"huong")))

# Hướng chảy: mỗi ô hai số int16, cos và sin nhân 32767.
func read_flow(zip:ZIPReader,shape:PackedFloat64Array) -> bool:
	if shape.size()!=3 or not zip.file_exists("huong.bin"):
		return false
	var wide := int(shape[0])
	var high := int(shape[1])
	var cell := shape[2]
	var bytes := zip.read_file("huong.bin")
	if wide<1 or high<1 or cell<1.0 or bytes.size()!=wide*high*4:
		return false
	var values := PackedFloat32Array()
	values.resize(wide*high*2)
	for i:int in values.size():
		values[i] = float(bytes.decode_s16(i*2))/32767.0
	flow = Image.create_from_data(wide,high,false,Image.FORMAT_RGF,values.to_byte_array())
	flow.convert(Image.FORMAT_RGH)
	flow_area = Rect2(0.0,area.size.y-cell*high,cell*wide,cell*high)
	return true

static func wet(red:PackedByteArray) -> bool:
	var dry := 0
	for value:int in DRY+1:
		dry += red.count(value)
	return dry<red.size()

static func picture(zip:ZIPReader,name:String) -> Image:
	if not zip.file_exists(name):
		return null
	var image := Image.new()
	return image if image.load_webp_from_buffer(zip.read_file(name))==OK and not image.is_empty() else null

# Không có hoặc không phải số thì là NAN.
static func number(row:Dictionary,key:String) -> float:
	var value:Variant = row.get(key)
	return float(value) if value is float or value is int else NAN

static func word(row:Dictionary,key:String) -> String:
	var value:Variant = row.get(key)
	return value if value is String else ""

static func list(row:Dictionary,key:String) -> Array:
	var value:Variant = row.get(key)
	return value if value is Array else []

# Các dòng có đúng count số; dòng hỏng thì bỏ.
static func spots(doc:Dictionary,key:String,count:int) -> Array[PackedFloat64Array]:
	var result:Array[PackedFloat64Array] = []
	for value:Variant in list(doc,key):
		if not value is Array:
			continue
		var spot := floats(value)
		if spot.size()==count:
			result.append(spot)
	return result

# Rỗng khi có phần không phải số.
static func floats(row:Array) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for part:Variant in row:
		if not (part is float or part is int):
			return PackedFloat64Array()
		result.append(float(part))
	return result
