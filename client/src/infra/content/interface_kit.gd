extends RefCounted
# Bộ hình giao diện dùng chung (KiemTheMobile#315). regions/ui.json ghi gói của từng nhóm hình và gói font. Ở đây chỉ kiểm và
# lập bảng món; ui/kit.gd đọc và giải nén từng hình khi có màn dùng tới, nên hình chưa dùng không chiếm bộ nhớ.
const Buffers = preload("browser_buffers.gd")
const Region = preload("region.gd")
const Layouts = preload("panel_layouts.gd")
# Nhóm hình của các màn đã chuyển.
const GROUPS := ["chung"]
# Nhóm thay hình cũ theo từng món, và nhóm của từng cụm màn. Thiếu hay hỏng một nhóm thì chỉ cụm đó giữ hình cũ.
const EXTRAS := ["chan-dung","ky-nang","hud","nhan-vat","hoat-dong","xa-hoi","vao-game","trang-bi","vat-pham","bieu-cam","nhan-ten","am","chuyen-dong","huong-dan","nguoi-dan","che-tao"]
# Hình của màn mở đầu, màn tải và màn đọc dữ liệu, nằm sẵn trong app vì các màn này hiện trước khi tải được gì.
# Dựng bằng scripts/opening_pack.py.
const OPENING := "opening.zip"
const SCHEMA := "kiemthe.ui.thuymac.v1"

# Một gói đang mở. Hình nằm trong gói tới lúc cần, luồng nào cũng đọc được.
class Archive:
	var zip := ZIPReader.new()
	var lock := Mutex.new()

	func bytes(entry:String) -> PackedByteArray:
		lock.lock()
		var result := Buffers.read(zip,entry)
		lock.unlock()
		return result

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
		if picture.load_webp_from_buffer(pieces[name].pack.bytes(name+".webp"))!=OK:
			return {}
		if name!="nen_tai":                                    # nền hiện gần cỡ gốc, không cần mipmap
			picture.generate_mipmaps()
		result[name] = ImageTexture.create_from_image(picture)
	return result

# files: tên nhóm -> đường dẫn gói. Trả tên nhóm -> tên món -> rong, cao, lat, quang và pack để đọc byte bằng bytes("tên món.webp").
# Font và WAV thì có sẵn byte trong data. Tệp khác hình và font ghi theo tên đầy đủ, có file và pack. Hình sai cỡ hoặc cụt thì coi như thiếu món.
static func read(files:Dictionary) -> Dictionary:
	var result := {}
	for group in files:
		var pack := Archive.new()
		var zip := pack.zip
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
			elif name.get_extension()=="wav":
				result[group][name] = {"data":Buffers.read(zip,name)}
			elif sizes.has(key) and valid(sizes[key]) and extent(Buffers.read(zip,name))==Vector2i(sizes[key].rong,sizes[key].cao):
				result[group][key] = {"pack":pack}.merged(sizes[key])
			elif name.get_extension() not in ["webp",""] and name!="ui.json":
				result[group][name] = {"pack":pack,"file":true}      # tệp đi kèm, giữ cả đuôi; nơi dùng tự đọc và tự kiểm
	return result

# Cỡ ghi ở đầu file WebP, không phải giải nén. ZERO khi không phải WebP hoặc file cụt.
static func extent(bytes:PackedByteArray) -> Vector2i:
	if bytes.size()<30 or bytes.slice(0,4).get_string_from_ascii()!="RIFF" or bytes.slice(8,12).get_string_from_ascii()!="WEBP" \
			or bytes.decode_u32(4)+8>bytes.size():
		return Vector2i.ZERO
	match bytes.slice(12,16).get_string_from_ascii():
		"VP8 ":
			return Vector2i(bytes.decode_u16(26)&0x3fff,bytes.decode_u16(28)&0x3fff)
		"VP8L":
			var bits := bytes.decode_u32(21)
			return Vector2i((bits&0x3fff)+1,((bits>>14)&0x3fff)+1)
		"VP8X":
			return Vector2i((bytes.decode_u32(24)&0xffffff)+1,(bytes.decode_u32(26)>>8)+1)
	return Vector2i.ZERO

static func valid(piece) -> bool:
	return piece is Dictionary and Layouts.numbers([piece.get("rong"),piece.get("cao")],2) \
		and Layouts.numbers(piece.get("lat",[0,0,0,0]),4) and Layouts.numbers(piece.get("quang",[0,0,0,0]),4)
