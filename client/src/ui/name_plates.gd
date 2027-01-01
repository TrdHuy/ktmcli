extends Control
# Nhãn trên đầu theo bộ Thủy Mặc (KiemTheMobile#335): tên, bang hội, danh hiệu, tài phú, quan hàm, thanh máu và bong bóng chat.
# Node này được tạo ở màn chờ vào map đầu tiên và bật sẵn, bản QA có nút Nhãn mới trong Thiết Lập để tắt. monster_headers.gd và role_headers.gd vẫn tính hàng, thời
# gian chờ và số chỗ như cũ; ở đây chỉ đổi hàng của chúng sang hàng của nhan_lop.gd. Biển bày bán và tên đồ rơi cũng vẽ ở đây, nút bấm vẫn của stall_labels.gd. nhan_lop.gd và hieu_ung.gd chép từ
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
	var spec:Variant

	func run() -> void:
		for name:String in names:
			var bytes:PackedByteArray = pack.bytes(name)
			files[name] = bytes
		var sheet:PackedByteArray = files["nhan.png"]
		var table:PackedByteArray = files["nhan.json"]
		spec = JSON.parse_string(table.get_string_from_utf8())
		if picture.load_png_from_buffer(sheet)==OK and sound(spec):
			Layer.duc_ruot(picture,spec.khung)
			for frame:Dictionary in spec.khung.values():
				if frame.has("duc"):
					frame.duc[0].edge = outline(picture,frame.duc[0])
			picture.generate_mipmaps()

	# Đường viền lòng khung, đọc từ hình ruột mà duc_ruot() vừa cắt: từng cột (x, mép trên, mép dưới) theo điểm của khung, bỏ cột thừa trên đoạn thẳng.
	static func outline(sheet:Image,cut:Dictionary) -> PackedVector3Array:
		var part:Array = cut.manh[0]
		var low:int = int(part[1])+int(part[3])
		var all := PackedVector3Array()
		for x:int in range(int(part[0]),int(part[0])+int(part[2])):
			var best := Vector2i.ZERO                            # đoạn liền dài nhất của cột
			var top := -1
			for y:int in range(int(part[1]),low+1):
				var solid:bool = y<low and sheet.get_pixel(int(cut.o[0])+x,int(cut.o[1])+y).a>=0.5
				if solid and top<0:
					top = y
				elif not solid and top>=0:
					if y-top>best.y-best.x:
						best = Vector2i(top,y)
					top = -1
			if best.y>best.x:
				all.append(Vector3(x+0.5,best.x,best.y))
		return thin(all)

	static func thin(all:PackedVector3Array) -> PackedVector3Array:
		var worst:float = 0.5
		var at:int = 0
		for i:int in range(1,all.size()-1):
			var line:Vector3 = all[0].lerp(all[-1],inverse_lerp(all[0].x,all[-1].x,all[i].x))
			var off:float = maxf(absf(line.y-all[i].y),absf(line.z-all[i].z))
			if off>worst:
				worst = off
				at = i
		if not at:
			return PackedVector3Array([all[0],all[-1]]) if all.size()>1 else all
		var result:PackedVector3Array = thin(all.slice(0,at+1))
		result.append_array(thin(all.slice(at)).slice(1))
		return result

	static func sound(spec) -> bool:
		return spec is Dictionary and PARTS.all(func(key): return spec.get(key) is Dictionary) and FRAMES.all(func(key): return spec.khung.get(key) is Dictionary)

var layer:Control                                            # null khi chưa nạp xong hoặc gói không dùng được
var loading := false
var stopped := false
const PATIENCE := 3000                                       # mili giây màn chờ đợi thêm sau khi map đã sẵn sàng
const PAUSE := 250                                           # một khung dài hơn thế thì chỉ tính bấy nhiêu, vì app có thể vừa ở nền ra
var waited := 0
var seen := 0
const SIGN_ROOM := 300                                       # nhan_lop.gd vẽ biển rộng tới đây, tên dài hơn phải cắt trước
# Hai màu này là trang bị thường và món không phải trang bị (GetItemNameColor của server). Còn lại là đồ quý, tên có khung.
const PLAIN := [Color("ffffff"),Color("78ff1f")]
# nhan_lop.gd so từng cặp nhãn để xếp tầng: 200 món làm khựng 17 ms trên PC. Nhiều món hơn thế này thì trả cho item_headers.gd vẽ.
const HEAP := 60
var cuts := {}
var last := []
var life_sheets := preload("life_sheets.gd").new()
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
	var spec = reader.spec
	if not Reader.sound(spec):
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

# moved: hàng của nhãn cũ vừa đổi. Cảnh đứng yên thì không dựng lại hàng nào. titles: id người chơi -> mã danh hiệu.
# Trả lời true là tên đồ rơi để bản cũ vẽ. signs: stall_labels.gd. loot: đồ rơi trong khung hình, theo khuôn Loot.project() của game.
func refresh(moved:bool,roles,monsters,titles,role:int,monster:int,signs=null,loot:=[]) -> bool:
	if not layer:
		return true
	var names := drops(loot)
	var heaped := names.size()>HEAP
	var view := get_viewport_rect().size
	var now := [view,roles.bubbles.size(),role,monster]
	if moved or last!=now or rows.is_empty():
		last = now
		layer.size = view
		rows = [people(roles.rows,roles.bubbles,titles,role),creatures(monsters.rows,monster)]
	var boards:Dictionary = signs.shown() if signs else {}
	layer.dat(rows[0],rows[1],stalls(boards)+([] if heaped else names))
	if boards:
		signs.settle(places(boards))
	return heaped

# nhan_lop.gd lấy người có uu_tien lớn nhất làm tâm khi chọn ai giữ hiệu ứng đủ. Biển người khác phải thấp hơn bản thân (2); biển của mình
# nằm ngay trên đầu mình nên cao hơn được.
func stalls(boards:Dictionary) -> Array:
	var result := []
	for id in boards:
		result.append({"id":"b%d"%id,"kieu":"bien","point":boards[id][0],"name":cut(boards[id][1]),"uu_tien":3 if boards[id][2] else 1})
	return result

# Vùng bấm theo đúng thứ tự trước sau của xep_tang(): biển của mình trước, rồi tới biển đứng thấp hơn trên màn hình.
func places(boards:Dictionary) -> Dictionary:
	var keys := boards.keys()
	keys.sort_custom(func(a,b):
		if boards[a][2]!=boards[b][2]:
			return boards[b][2]
		return boards[a][0].y<boards[b][0].y if boards[a][0].y!=boards[b][0].y else "b%d"%a>"b%d"%b)
	var result := {}
	for id in keys:
		var name := "kb%d"%id
		result[id] = layer.vung(name) if layer.song[name].mo>0 else Rect2()
	return result

func drops(loot:Array) -> Array:
	var result := []
	for index in mini(loot.size(),preload("header_slots.gd").CAPACITY):
		var drop:Dictionary = loot[index]
		if drop.title:
			var fine:bool = drop.color not in PLAIN
			result.append({"id":"r%d"%drop.id,"kieu":"roi","point":drop.header,"name":drop.title,"color":drop.color,"quy":fine,"uu_tien":-1 if fine else -2})
	return result

# Tờ vẽ hoạt ảnh máu, ngay trên ruột thanh của tầng chứa nhãn nên bị các tầng trước che và mờ theo tầng. Nhãn đang ẩn thì không có tờ.
func life_sheet(key:String) -> RID:
	var plate:Dictionary = layer.song.get(key,{})
	return life_sheets.take(plate.tang,layer.lop[plate.tang].ruot.get_canvas_item()) if plate.get("thanh") and plate.mo>0 else RID()

# Lòng thanh máu khi đầy, rỗng khi nhãn chưa dựng. key như của nhan_lop.gd: "v" là người, "q" là quái, rồi tới id của hàng.
func life_box(key:String) -> Rect2:
	var plate:Dictionary = layer.song.get(key,{})
	return Rect2(plate.goc+plate.thanh[0][0].position,plate.thanh[0][0].size) if plate.get("thanh") else Rect2()

# Bề dày viền của khung thanh máu.
func life_rim(key:String) -> float:
	var skin:Array = layer.song[key].thanh[0][2] if layer.song.get(key,{}).get("thanh") else []
	return skin[0][0].lan[1]*skin[2] if skin else 2*layer.ty

# Đường viền của lòng thanh theo life_trail.gd, rỗng khi lòng là hình chữ nhật. Hai đầu khung giữ tỉ lệ, chỉ đoạn giữa co giãn, như ba_doan().
func life_edge(key:String) -> PackedVector3Array:
	var result := PackedVector3Array()
	var bar:Array = layer.song[key].thanh[0] if layer.song.get(key,{}).get("thanh") else []
	if bar and bar[2]:
		var skin:Dictionary = bar[2][0][0]
		var frame:Rect2 = bar[2][1]
		var factor:float = bar[2][2]
		var shift:Vector2 = frame.position-bar[0].position
		for spot in skin.edge:
			var x:float = spot.x*factor if spot.x<skin.o[2]/2.0 else frame.size.x-(skin.o[2]-spot.x)*factor
			result.append(Vector3(shift.x+x,shift.y+spot.y*factor,shift.y+spot.z*factor))
	return result

func cut(text:String) -> String:
	if not cuts.has(text):
		if cuts.size()>200:
			cuts.clear()
		var short := text
		while short and layer.do_chu("nho",short if short==text else short+"…")>SIGN_ROOM*layer.ty:
			short = short.left(-1)
		cuts[text] = text if short==text else short+"…"
	return cuts[text]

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
