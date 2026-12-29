extends Control
# Nhãn trên đầu theo bộ Thủy Mặc (KiemTheMobile#335): tên, bang hội, danh hiệu, tài phú, quan hàm, thanh máu và bong bóng chat.
# Node này được tạo ở màn chờ vào map đầu tiên và bật sẵn, bản QA có nút Nhãn mới trong Thiết Lập để tắt. monster_headers.gd và role_headers.gd vẫn tính hàng, thời
# gian chờ và số chỗ như cũ; ở đây chỉ đổi hàng của chúng sang hàng của nhan_lop.gd. nhan_lop.gd và hieu_ung.gd chép từ
# UI/cong-cu/nhan-ten của repo Sketch, sửa ở đó trước.
signal settled(fault:String)

const Layer = preload("nhan_lop.gd")
const Spans = preload("name_spans.gd")
const PACK := "nhan-ten"
const FONTS := ["font/ChiTangBong-NhanVat","font/ChiTangBong-BangHoi","font/ChiTangBong-Title"]
const PARTS := ["khung","kieu","muc","mau","bac","rong_thanh"]
const FRAMES := ["dh_ca_nhan","dong_bang","nen_ten","npc_ten","npc_chuc","o_cap","thanh_hp","thanh_mp","thanh_boss","bong_bong","ruot","bong"]
const TEAM := {"Icon_Doitruong":"truong","Icon_Doivien":"vien"}
# MonsterTypes của server. monster_headers.gd đã tách quái thường, còn lại đều là quái mạnh.
const ELITES := [1,2]

# Đọc gói và giải nén ảnh lớn ở luồng nền. Mọi giá trị khai kiểu, xem kit.decode().
class Reader:
	var pack:Object
	var names:PackedStringArray
	var files:Dictionary[String,PackedByteArray] = {}
	var picture:Image = Image.new()

	func run() -> void:
		for name:String in names:
			var bytes:PackedByteArray = pack.bytes(name)
			files[name] = bytes
		var sheet:PackedByteArray = files["nhan.png"]
		if picture.load_png_from_buffer(sheet)==OK:
			picture.generate_mipmaps()

var layer:Control                                            # null khi chưa nạp xong hoặc gói không dùng được
var loading := false
var stopped := false
const PATIENCE := 3000                                       # mili giây màn chờ đợi thêm sau khi map đã sẵn sàng
const PAUSE := 250                                           # một khung dài hơn thế thì chỉ tính bấy nhiêu, vì app có thể vừa ở nền ra
var waited := 0
var seen := 0
var last := []
var rows := []                                               # [người, quái và NPC] theo khuôn của nhan_lop.gd

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE

# Có lỗi nào thì bỏ cả bộ và báo tên lỗi, nhãn cũ còn nguyên.
func prepare(kit):
	loading = true
	var fault := await build(kit)
	loading = false
	if stopped:
		queue_free()
		return
	if fault and layer:
		layer.queue_free()
		layer = null
	settled.emit(fault)

# Gọi mỗi khung khi map đã sẵn sàng mà nhãn còn nạp.
func expired(now:int) -> bool:
	if not loading:
		return false
	if seen:
		waited += mini(now-seen,PAUSE)
	seen = now
	return waited>PATIENCE

# Đang nạp dở thì đợi nạp xong mới xóa, vì build() còn chạy tiếp trên node này.
func stop():
	stopped = true
	hide()
	if not loading:
		queue_free()

func build(kit) -> String:
	var reader := Reader.new()
	var files:Dictionary = kit.files(PACK)
	for name in ["nhan.png","nhan.json","nhan-khung.gdshader","nhan-chu.gdshader","hieu-ung.json"]:
		if not files.has(name):
			return "thiếu "+name
	var fonts := FONTS.map(kit.font)
	if null in fonts:
		return "thiếu font"
	reader.pack = files["nhan.png"].pack
	reader.names = PackedStringArray(files.keys())
	var handle := WorkerThreadPool.add_task(reader.run)
	while not WorkerThreadPool.is_task_completed(handle):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(handle)
	var spec = JSON.parse_string(reader.files["nhan.json"].get_string_from_utf8())
	if not sound(spec):
		return "nhan.json hỏng"
	if reader.picture.is_empty():
		return "nhan.png hỏng"
	var shaders := ["nhan-khung.gdshader","nhan-chu.gdshader"].map(func(name): return Layer.HieuUng.dich(reader.files[name].get_string_from_utf8()))
	if null in shaders:
		return "shader không biên dịch được"
	if stopped:
		return "đã tắt"
	var next := Layer.new()
	next.size = get_viewport_rect().size
	add_child(next)
	next.nap(ImageTexture.create_from_image(reader.picture),spec,shaders[0],shaders[1],fonts[0],fonts[1],fonts[2])
	await warm(next,reader.files)
	layer = next
	return ", ".join(layer.hieu.loi)

# Dịch shader và vẽ thử từng hiệu ứng. Hiệu ứng nào máy này không vẽ được thì hieu_ung.gd ghi vào loi.
func warm(next:Control,files:Dictionary):
	await next.nap_hieu_ung(files)

static func sound(spec) -> bool:
	return spec is Dictionary and PARTS.all(func(key): return spec.get(key) is Dictionary) and FRAMES.all(func(key): return spec.khung.get(key) is Dictionary)

# moved: hàng của nhãn cũ vừa đổi. Cảnh đứng yên thì không dựng lại hàng nào. titles: id người chơi -> mã danh hiệu.
func refresh(moved:bool,roles,monsters,titles,role:int,monster:int):
	if not layer:
		return
	var view := get_viewport_rect().size
	var now := [view,roles.bubbles.size(),role,monster]
	if moved or last!=now or rows.is_empty():
		last = now
		layer.size = view
		rows = [people(roles.rows,roles.bubbles,titles,role),creatures(monsters.rows,monster)]
	layer.dat(rows[0],rows[1])

func people(source:Array,bubbles:Dictionary,titles,target:int) -> Array:
	var result := []
	for row in source:
		var name := paint(row.name,row.color)
		var entry := {"id":row.id,"point":row.point,"hp":row.hp,"mp":row.mp,"hp_color":row.hp_color,"name":name[0],"color":name[1],
			"guild":paint(row.guild)[0],"title":paint(row.title)[0],"personal":paint(row.personal)[0],
			"doi":TEAM.get(row.team,""),"pk":row.pk.trim_prefix("PK ").to_int(),"uu_tien":2 if row.leader else int(row.id==target)}
		if row.mantle:
			entry.tai_phu = layer.bac_cua("tai_phu",row.mantle.RoleValue)
		if row.office:
			entry.quan_ham = layer.bac_cua("quan_ham",row.office.ID)
		if row.personal:
			var style:Dictionary = layer.bac_cua("danh_hieu",titles.call(row.id))
			if style:
				entry.danh_hieu = style
		var chat:Dictionary = bubbles.get(row.id,{})
		if chat and chat.ready:
			entry.chat = chat.text
			entry.chat_mo = chat.alpha
		result.append(entry)
	return result

func creatures(source:Array,target:int) -> Array:
	var result := []
	for row in source:
		if not row.bar and not row.name:
			continue
		var entry := {"id":row.id,"point":row.point,"bar":row.bar,"percent":row.percent,"name":paint(row.name)[0],"title":paint(row.title)[0]}
		if row.bar:
			var unit:Dictionary = row.owner
			entry.uu_tien = int(target>0 and unit.get(1,0)==target)
			if row.boss:
				entry.bac = "tinh_anh" if unit.get(17,0) in ELITES else "boss"
			if row.name:                                         # người chơi tắt tên thì chỉ còn thanh máu
				entry.cap = unit.get(5,0)
				entry.he = unit.get(4,0) if row.icon else 0
		result.append(entry)
	return result

# Tên có thẻ màu của server: nhãn mới tô cả dòng một màu, lấy màu của đoạn đầu.
static func paint(text:String,base:=Color.WHITE) -> Array:
	if not text.contains("<"):
		return [text,base]
	var parts := Spans.read(text,base)
	return ["".join(parts.map(func(part): return part[0])),parts[0][1] if parts else base]
