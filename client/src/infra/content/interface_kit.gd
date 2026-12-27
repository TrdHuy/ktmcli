extends RefCounted
# Bộ hình giao diện dùng chung (KiemTheMobile#315). regions/ui.json ghi gói của từng nhóm hình và gói font. Ở đây chỉ kiểm và
# đọc byte ra khỏi gói; ui/kit.gd giải nén từng hình khi có màn dùng tới, nên hình chưa dùng không chiếm bộ nhớ.
const Buffers = preload("browser_buffers.gd")
const Region = preload("region.gd")
const Layouts = preload("panel_layouts.gd")
# Nhóm hình của các màn đã chuyển.
const GROUPS := ["chung"]
# Nhóm thay hình cũ theo từng món, và nhóm của từng cụm màn. Thiếu hay hỏng một nhóm thì chỉ cụm đó giữ hình cũ.
const EXTRAS := ["chan-dung","ky-nang","hud","nhan-vat","hoat-dong","xa-hoi","vao-game"]
# Hình của màn mở đầu, màn tải và màn đọc dữ liệu, nằm sẵn trong app vì các màn này hiện trước khi tải được gì.
# Dựng bằng scripts/opening_pack.py.
const OPENING := "opening.zip"
const SCHEMA := "kiemthe.ui.thuymac.v1"

# Tên nhóm -> gói cần có. Rỗng khi chỉ mục thiếu một gói, vì thiếu font hay thiếu hình thì cũng không dùng được.
static func wanted(index) -> Dictionary:
	if not index is Dictionary or str(index.get("schema")) not in ["1","1.0"] or not index.get("packs") is Dictionary:
		return {}
	var result := {"font":index.get("font")}
	for group in GROUPS:
		result[group] = index.packs.get(group)
	return result if result.values().all(Region.item) else {}

static func extras(index:Dictionary) -> Dictionary:
	var result := {}
	for group in EXTRAS:
		if Region.item(index.packs.get(group)):
			result[group] = index.packs[group]
	return result

# Tên món -> Texture2D.
func opening() -> Dictionary:
	var result := {}
	var folder:String = get_script().resource_path.get_base_dir()
	var pieces:Dictionary = read({"opening":folder.path_join(OPENING)}).get("opening",{})
	for name in pieces:
		var picture := Image.new()
		if picture.load_webp_from_buffer(pieces[name].data)!=OK:
			return {}
		if name!="nen_tai":                                    # nền hiện gần cỡ gốc, không cần mipmap
			picture.generate_mipmaps()
		result[name] = ImageTexture.create_from_image(picture)
	return result

# files: tên nhóm -> đường dẫn gói. Trả tên nhóm -> tên món -> {"data": byte} kèm rong, cao, lat, quang của món.
static func read(files:Dictionary) -> Dictionary:
	var result := {}
	for group in files:
		var zip := ZIPReader.new()
		if Buffers.open(zip,files[group])!=OK:
			return {}
		var sizes = {}
		if zip.file_exists("ui.json"):
			sizes = JSON.parse_string(Buffers.read(zip,"ui.json").get_string_from_utf8())
			sizes = sizes.get("mon") if sizes is Dictionary and sizes.get("schema") is String and sizes.schema==SCHEMA else null
		if not sizes is Dictionary:
			push_warning("INTERFACE_KIT invalid pack ",group)
			return {}
		result[group] = {}
		for name in zip.get_files():
			var key := name.get_basename()
			if name.get_extension()=="ttf":
				result[group][key] = {"data":Buffers.read(zip,name)}
			elif sizes.has(key) and valid(sizes[key]):
				result[group][key] = {"data":Buffers.read(zip,name)}.merged(sizes[key])
	return result

static func valid(piece) -> bool:
	return piece is Dictionary and Layouts.numbers([piece.get("rong"),piece.get("cao")],2) \
		and Layouts.numbers(piece.get("lat",[0,0,0,0]),4) and Layouts.numbers(piece.get("quang",[0,0,0,0]),4)
