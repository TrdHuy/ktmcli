extends RefCounted
# Đọc bố cục bảng do scripts/panel_layouts.py sinh. Gói cũ không có panels.json thì trả về rỗng, bảng nào hỏng
# thì bỏ riêng bảng đó. Client vẫn chạy với giao diện vẽ bằng code.
const Buffers = preload("browser_buffers.gd")

static func read(zip:ZIPReader) -> Dictionary:
	if not zip.file_exists("panels.json"):
		return {}
	var data = JSON.parse_string(Buffers.read(zip,"panels.json").get_string_from_utf8())
	if not data is Dictionary or data.get("schema")!=1 or not data.get("panels") is Dictionary or not numbers(data.get("canvas"),2):
		push_warning("PANEL_LAYOUTS invalid index")
		return {}
	var font:FontFile
	if zip.file_exists("panel_font.ttf"):
		font = FontFile.new()
		font.data = Buffers.read(zip,"panel_font.ttf")
	var result := {}
	for key in data.panels:
		var panel = data.panels[key]
		if not panel is Dictionary or not panel.get("root") is Dictionary or not panel.get("sprites") is Dictionary:
			push_warning("PANEL_LAYOUTS invalid panel ",key)
			continue
		var name := str(panel.get("sheet"))+".webp"
		var image := Image.new()
		if not zip.file_exists(name) or image.load_webp_from_buffer(Buffers.read(zip,name))!=OK:
			push_warning("PANEL_LAYOUTS missing sheet ",key)
			continue
		if not panel.sprites.values().all(func(box): return fits(box,image.get_size())):
			push_warning("PANEL_LAYOUTS invalid sprite box ",key)
			continue
		result[key] = {"canvas":Vector2(data.canvas[0],data.canvas[1]),"sprites":panel.sprites,"root":panel.root,
			"sheet":ImageTexture.create_from_image(image),"font":font}
	return result

static func numbers(value,count:int) -> bool:
	if not value is Array:
		return false
	var list:Array = value                                   # có kiểu: hàm này chạy cả ở luồng nền, xem decode() trong ui/kit.gd
	return list.size()==count and list.all(func(n): return typeof(n) in [TYPE_INT,TYPE_FLOAT])

# [x, y, rộng, cao], thêm [trái, trên, phải, dưới] nếu hình có viền 9-slice.
static func fits(box,extent:Vector2i) -> bool:
	if not numbers(box,4) and not numbers(box,8):
		return false
	return box[2]>0 and box[3]>0 and Rect2(Vector2.ZERO,extent).encloses(Rect2(box[0],box[1],box[2],box[3]))
