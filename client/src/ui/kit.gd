extends RefCounted
# Bộ hình Thủy Mặc (KiemTheMobile#315): chỗ duy nhất tra món theo "nhóm/tên" và biết cỡ, lề, quầng sáng, font, màu chữ của bộ.
# Màn muốn dùng thì hỏi ready() với mọi món nó cần. false thì giữ nguyên giao diện cũ của cả màn.
const InkBox = preload("ink_box.gd")
const Region = preload("recharge_card.gd")
const Fit = preload("fit_text.gd")
const Markup = preload("markup.gd")
const BoundCoin = preload("bound_coin.gd")
const Motion = preload("motion_table.gd")
const FACES := "chan-dung"
const SKILLS := "ky-nang"
const GOODS := ["trang-bi","vat-pham"]
const STICKERS := "bieu-cam"
const TITLE := "font/ChiTangBong-Title"                      # tiêu đề, nút
# Ba vai trò của chữ nội dung (KiemTheMobile#431, #447).
const TEXT := "font/ChiTangBong-The"                         # thường: nội dung, số
const SECTION := "font/ChiTangBong-TheMuc"                   # đậm, đứng: phần đậm trong nội dung, tiêu đề mục
const VALUE := "font/ChiTangBong-TheDam"                     # nghiêng đậm: tên món, giá trị
const TAG := "font/ChiTangBong-Nhan"                         # viên nhãn của thẻ vật phẩm, gói chưa có thì như TEXT
const BRIGHT := "font/sang"                                  # chữ nhỏ sáng màu nằm trên hình hoặc trên cảnh: SECTION, vì chữ sáng trên nền tối trông mảnh đi
const FORMER := "font/ChiTangBong-Text"                      # font nội dung của gói cũ, dùng khi gói chưa có ba font trên
# Ba font trên có chữ thường cao hơn 18% và câu dài hơn 14% so với FORMER. Thu lại bấy nhiêu thì câu dài bằng cũ, chữ thường vẫn cao hơn 4%,
# nên mọi cỡ chữ và chỗ đặt chữ của các bảng giữ nguyên.
const BULK := 0.88
const INK := Color("23282d")                                 # chữ trên giấy
const CREAM := Color("f6e7c1")                               # chữ trên nền mực và nút màu
const EDGE := Color("14191c")                                # viền chữ trên cảnh game
const ACCENT := Color("a02a25")                              # chữ cần chú ý trên giấy
const PAPER := Color("e2d2c1")                               # chỗ sẫm nhất của giấy có chữ, để tính tương phản
const SLATE := Color("2c363f")                               # chỗ sáng nhất của nền mực có chữ
const CONTRAST := 4.5
const GOLD := Color("7a5400")                               # chữ vàng trên giấy ở chỗ đỏ đã mang nghĩa khác
const EMBER := Color("a03a00")                              # chữ cam trên giấy
# Ô vật phẩm theo phẩm chất: món thường, rồi trang bị xanh lá, lam, tím, từ cam trở lên.
const RIMS := ["chung/o_thuong","chung/o_tot","chung/o_hiem","chung/o_tran_quy","chung/o_tuyet_pham"]
const TAIL := 0.22                                          # nét cuối của font nghiêng nhô ra ngoài bề ngang của chữ, so với cỡ chữ
const TAILS := {TEXT:0.04,SECTION:0.04,VALUE:0.14,TAG:0.0}          # font đứng gần như không nhô
const PLATE_ENDS := 146.0/52                                 # hoa văn hai đầu biển so với chiều cao, chữ không đè lên
# Lỗ của khung tròn: đường kính theo bề ngang hình, rồi tâm theo hai cạnh hình.
const HOLES := {"hud/khung_chan_dung":Vector3(0.7,0.506,0.492),"hud/khung_muc_tieu":Vector3(0.69,0.498,0.522),
	"hud/vong_ky_nang":Vector3(0.84,0.497,0.508),"hud/vong_dang_chon":Vector3(0.71,0.503,0.512),
	"hud/vong_phu":Vector3(0.87,0.5,0.5)}
# Đường viền lòng khung thanh ở đầu trái, vòng quanh hoa văn: từng cột [x, mép trên, mép dưới] so với chiều cao khung, đo trên hình khung.
const HOLLOWS := {"hud/thanh_khung":[[0.361,0.483,0.483],[0.533,0.333,0.633],[0.61,0.322,0.644],[0.689,0.378,0.622],[0.767,0.372,0.644],
		[0.833,0.333,0.722],[0.867,0.311,0.75],[0.922,0.233,0.75],[0.967,0.2,0.75]],
	"hud/khung_quai":[[1.01,0.4,0.457],[1.029,0.371,0.486],[1.057,0.333,0.533],[1.114,0.295,0.581],[1.171,0.362,0.6],[1.229,0.39,0.61],
		[1.305,0.39,0.619],[1.343,0.371,0.657],[1.4,0.314,0.714],[1.486,0.276,0.752]]}
const KIND := "ThuyMac"                                      # kiểu của các món trong theme()
const STATES := ["normal","hover","pressed","hover_pressed"]

const COINS := {"token_Icon_Bac":"chung/bac","token_Icon_BacKhoa":"chung/bac","token_Icon_Gold":"chung/dong","token_Icon_GoldKhoa":"chung/dong"}
const BOUND := ["token_Icon_BacKhoa","token_Icon_GoldKhoa"]     # loại khóa có thêm ổ khóa

# Huy hiệu ngũ hành ở khung mục tiêu và màn chính. Cỡ Small nằm trên đầu nhân vật, không thuộc phần này.
const SERIES := {"Iron":"nhan-vat/he_kim","Wood":"nhan-vat/he_moc","Water":"nhan-vat/he_thuy","Fire":"nhan-vat/he_hoa","Earth":"nhan-vat/he_tho"}

static var tints := RegEx.create_from_string("\\[color=([^\\]]+)\\]")
const LANES := 8                                             # số hình giải nén cùng lúc ở luồng nền
const STICKER := 72                                          # cạnh của biểu cảm giữ trong bộ nhớ, bằng ô to nhất trong bảng chọn trên màn 2K
const SHELF := 240                                           # số icon vật phẩm giữ lại, hơn một lần rưỡi túi và kho đang mở
const SHARP := 1.5                                           # icon vật phẩm nét hơn cỡ hiện bấy nhiêu, đủ cho màn 2K
const BUDGET := 3000                                         # micro giây mỗi khung hình để đưa hình lên GPU
static var clear := Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
var waiting := []                                            # hình chưa giải nén, theo thứ tự các màn hỏi
var active := []                                             # hình đang giải nén
var groups := {}
var made := {}
var goods := {}                                              # ô của vật phẩm trong ảnh ghép cũ -> [món trong gói, cỡ hiện]
var shelf := {}                                              # icon vật phẩm đang giữ, món vừa hỏi nằm cuối
var skills := {}                                             # ô trong ảnh ghép cũ -> món trong gói

func _init(data:Dictionary):
	groups = data

# Đưa hai nhóm thay theo từng món vào bảng hình mà mọi bảng đang dùng: chân dung thế đúng tên cũ, icon kỹ năng tra qua
# skill(), icon vật phẩm qua item(). Món nào gói thiếu hoặc hỏng thì hình cũ còn nguyên. icons và wares: mã icon -> ô trong ảnh ghép cũ.
func install(textures:Dictionary,icons:Dictionary,wares:={}):
	for face in groups.get(FACES,{}):
		var picture := image(FACES+"/"+face)
		if picture:
			textures[face] = picture
	for series in SERIES:
		for extent in ["Medium","Large"]:
			if image(SERIES[series]):
				textures["Elemental_%s_%s"%[series,extent]] = image(SERIES[series])
	for code in groups.get(SKILLS,{}):
		if icons.has(code):
			skills[tile(icons[code])] = SKILLS+"/"+code
	var badges := preload("quest_marker.gd").PIECES.map(image)
	if null not in badges:
		textures.quest_badges = badges
		textures.quest_lights = preload("quest_marker.gd").lights()
	stock(wares)
	if skills or goods:
		textures.kit = self

# Icon mới giữ cạnh dài của icon cũ, nên viên nhỏ vẫn nhỏ và chỗ vẽ không phải đổi. Hình rơi dưới đất dùng ảnh riêng, không thay.
func stock(wares:Dictionary):
	var pieces := {}
	for group in GOODS:
		for name in groups.get(group,{}):
			pieces[name] = group+"/"+name
	if not pieces:
		return
	for code in wares:
		var name:String = code.get_file()
		if code.begins_with("Icon/") and pieces.has(name):
			var row := piece(pieces[name])
			var box:Array = wares[code]
			var ratio:float = maxf(box[3],box[4])/maxf(row.rong,row.cao)
			goods[spot(box)] = [pieces[name],Vector2i((Vector2(row.rong,row.cao)*ratio).round()).maxi(1)]

# Hai thứ mọi bảng còn dùng của Godot: thanh cuộn xám và ô xám nháy lên khi nhấn một nút chỉ có hình.
func tidy(root:Node):
	if not ready(["chung/cuon_nen","chung/cuon_num"]):
		return
	for node in root.find_children("*","Control",true,false):
		if node is ScrollContainer or node is RichTextLabel or node is ItemList:
			var bars := [node.get_v_scroll_bar()]+([node.get_h_scroll_bar()] if not node is RichTextLabel else [])
			for bar in bars:
				if not bar.has_theme_stylebox_override("grabber"):
					scrollbar(bar)
		elif node is Button and node.flat:
			hush(node)

# Nút chỉ có hình dựng sau khi mở màn thì gọi riêng hàm này.
func hush(node:Button):
	for state in ["hover","pressed","hover_pressed","disabled","focus"]:
		if not node.has_theme_stylebox_override(state):
			node.add_theme_stylebox_override(state,StyleBoxEmpty.new())

static func tile(box:Array) -> Rect2:
	return Rect2(box[0],box[1],box[2],box[3])

# Hình của một icon kỹ năng hoặc hiệu ứng theo ô trong ảnh ghép cũ, vì game gửi ô chứ không gửi mã. null khi không có hình.
static func skill(textures:Dictionary,box:Array) -> Texture2D:
	if box.size()!=4 or not textures.get("skill_icons"):
		return null
	var kit = textures.get("kit")
	var cache:Dictionary = kit.made if kit else {}
	var key := tile(box)
	if not cache.has(key):
		var picture:Texture2D = kit.image(kit.skills[key]) if kit and kit.skills.has(key) else null
		cache[key] = picture if picture else Region.region(textures.skill_icons,key)
	return cache[key]

# Biểu cảm chat số index. old là hình cũ, dùng khi gói thiếu món đó. Mã gửi lên server vẫn là #index.
func sticker(index:int,old:Texture2D) -> Texture2D:
	var key := "%s/bc_%d"%[STICKERS,index]
	if not made.has(key):
		var row := piece(key)
		if not row.has("rong"):
			return old
		made[key] = blank(key,Vector2i(row.rong,row.cao),false,STICKER)
		waiting[-1].old = old
	return made[key]

static func spot(box:Array) -> Vector3i:
	return Vector3i(box[0],box[1],box[2])

# Icon một vật phẩm theo ô [trang, x, y, rộng, cao] trong ảnh ghép cũ. null khi không có hình.
static func item(textures:Dictionary,box:Array) -> Texture2D:
	if box.size()!=5:
		return null
	var sheet:Texture2D = textures.get("items%d"%int(box[0]))
	if not sheet:
		return null
	var kit = textures.get("kit")
	if kit and kit.goods.has(spot(box)):
		return kit.ware(box,sheet)
	return Region.region(sheet,Rect2(box[1],box[2],box[3],box[4]))

# Game có hơn một nghìn icon, mỗi cái một hình riêng, nên chỉ giữ SHELF cái hỏi gần nhất. Ô đang hiện tự giữ hình của nó.
func ware(box:Array,sheet:Texture2D) -> Texture2D:
	var key := spot(box)
	var picture:Texture2D = shelf.get(key)
	if picture:
		shelf.erase(key)
	else:
		var row:Array = goods[key]
		picture = blank(row[0],row[1],false,ceili(maxi(row[1].x,row[1].y)*SHARP))
		waiting[-1].old = Region.region(sheet,Rect2(box[1],box[2],box[3],box[4]))
	shelf[key] = picture
	if shelf.size()>SHELF:
		shelf.erase(shelf.keys()[0])
	return picture

func ready(names:Array) -> bool:
	return names.all(func(key): return image(key)!=null) and font(TITLE)!=null and font(TEXT)!=null

func piece(key:String) -> Dictionary:
	return groups.get(key.get_slice("/",0),{}).get(key.get_slice("/",1),{})

# Tệp đi kèm trong gói của một nhóm: tên tệp -> pack để đọc byte.
func files(group:String) -> Dictionary:
	var result := {}
	for name in groups.get(group,{}):
		if groups[group][name].get("file",false):
			result[name] = groups[group][name]
	return result

# Trả ngay một hình trong suốt đúng cỡ. Hình thật giải nén ở luồng nền rồi thay vào, nên mặc hình cho mọi bảng không làm đứng màn.
func image(key:String) -> Texture2D:
	if not made.has(key):
		var row := piece(key)
		made[key] = blank(key,Vector2i(row.rong,row.cao)) if row.has("rong") else null
	return made[key]

# most là cạnh dài nhất của hình giữ trong bộ nhớ, 0 thì giữ nguyên cỡ trong gói.
func blank(key:String,extent:Vector2i,turned:=false,most:=0) -> Texture2D:
	var result := ImageTexture.create_from_image(clear)
	result.set_size_override(extent)
	var frame:Signal = Engine.get_main_loop().process_frame
	if not frame.is_connected(step):
		frame.connect(step)
	waiting.append({"key":key,"pack":piece(key).pack,"texture":result,"extent":extent,"turned":turned,"most":most,"image":Image.new()})
	return result

# Nhiều luồng cùng chạy hàm này nên mọi giá trị phải khai kiểu. Phép toán trên giá trị không kiểu thì Godot ghi đệm vào mã lệnh ở lần
# chạy đầu, luồng khác đọc đúng lúc đó là sập game. Cũng không đưa job vào đây: luồng chính còn ghi vào từ điển đó.
static func decode(picture:Image,pack:Object,entry:String,turned:bool,most:int):
	if picture.load_webp_from_buffer(pack.bytes(entry))==OK:
		var longest:int = maxi(picture.get_width(),picture.get_height())
		if most>0 and longest>most:
			var ratio:float = float(most)/float(longest)
			picture.resize(maxi(1,roundi(picture.get_width()*ratio)),maxi(1,roundi(picture.get_height()*ratio)),Image.INTERPOLATE_LANCZOS)
		if turned:
			picture.rotate_90(CLOCKWISE)
		picture.generate_mipmaps()                               # hình lớn hơn cỡ hiện, không có mipmap thì răng cưa

func begin(job:Dictionary,urgent:=false):
	job.handle = WorkerThreadPool.add_task(decode.bind(job.image,job.pack,job.key.get_slice("/",1)+".webp",job.turned,job.most),urgent)
	active.append(job)

func finish(job:Dictionary):
	WorkerThreadPool.wait_for_task_completion(job.handle)
	active.erase(job)
	if job.image.is_empty():
		push_warning("INTERFACE_KIT invalid piece ",job.key)
		if not job.has("old"):
			return
		job.image = job.old.get_image()                          # gói hỏng đúng món này: về hình cũ
	# Cỡ không đổi nên không báo ra ngoài. Báo thì nút nở theo cỡ gốc của hình rồi không co lại.
	job.texture.set_block_signals(true)
	job.texture.set_image(job.image)
	job.texture.set_size_override(job.extent)
	job.texture.set_block_signals(false)

func step():
	var limit := Time.get_ticks_usec()+BUDGET
	for job in active.filter(func(item): return WorkerThreadPool.is_task_completed(item.handle)):
		finish(job)
		if Time.get_ticks_usec()>limit:
			return
	while waiting and active.size()<LANES and Time.get_ticks_usec()<limit:
		begin(waiting.pop_front())
	if not waiting and not active:
		Engine.get_main_loop().process_frame.disconnect(step)

# Các món của màn hiện ngay: giải nén song song và chờ xong.
func settle(names:Array):
	var urgent := waiting.filter(func(job): return job.key in names)
	waiting = waiting.filter(func(job): return job.key not in names)
	for job in urgent:
		begin(job,true)
	for job in active.duplicate():
		finish(job)

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE:
		for job in active:
			WorkerThreadPool.wait_for_task_completion(job.handle)

# Font để vẽ. Gói chưa có font của vai trò nào thì riêng vai trò đó lùi về font đang có.
func font(key:String) -> Font:
	if key==BRIGHT and cut(SECTION):
		return cut(SECTION)
	if key==TAG and cut(TAG):
		return cut(TAG)
	if key in [TEXT,BRIGHT,TAG]:
		return cut(TEXT) if cut(TEXT) else cut(FORMER)
	if key in [SECTION,VALUE]:
		for role in [key,VALUE]:
			if cut(role):
				return cut(role)
		return bold(TEXT)
	return cut(key)

# Nét đậm. Font khác chữ nội dung chỉ có một nét nên phải tô đậm thêm.
func heavy(key:String) -> Font:
	return font(SECTION) if key==TEXT else bold(key)

func bold(key:String) -> Font:
	var name := key+"#dam"
	if not made.has(name):
		made[name] = Fit.embolden(font(key))
	return made[name]

# Đúng font này trong gói, null khi gói không có. Ký tự bộ font không có thì lấy ở font mặc định của client.
func cut(key:String) -> Font:
	if not made.has(key):
		made[key] = null
		var row := piece(key)
		if row:
			var letters := FontFile.new()
			letters.data = shrink(row.data,BULK) if key in [TEXT,SECTION,VALUE] else row.data
			letters.generate_mipmaps = true
			if letters.get_face_count()>0:
				letters.fallbacks = [ThemeDB.fallback_font]
				letters.set_meta(Fit.TAIL,TAILS[key]*BULK if TAILS.has(key) else TAIL)   # mọi phép đo của fit_text.gd tự trừ phần nhô ra
				made[key] = letters
	return made[key]

# Thu nét và bề ngang của một font TrueType, giữ nguyên chiều cao dòng: tăng số đơn vị mỗi cỡ (bảng head) và chân, đỉnh dòng (bảng hhea).
# Godot không có tỉ lệ riêng cho từng font, còn đổi cỡ ở từng chỗ thì chỗ tự vẽ, chỗ tự đo và chỗ đặt font sẽ lệch nhau.
static func shrink(source:PackedByteArray,ratio:float) -> PackedByteArray:
	var number := func(at:int,bytes:int) -> int:             # số trong font xếp byte cao trước
		return source.slice(at,at+bytes).hex_encode().hex_to_int() if at+bytes<=source.size() else 0
	if number.call(0,4)!=0x10000:
		return source
	var spots := {}
	for at in range(12,12+number.call(4,2)*16,16):
		spots[source.slice(at,at+4).get_string_from_ascii()] = number.call(at+8,4)
	if not spots.has_all(["head","hhea"]) or maxi(spots.head+20,spots.hhea+8)>source.size():
		return source
	var result := source.duplicate()
	for at in [spots.head+18,spots.hhea+4,spots.hhea+6]:
		var value:int = number.call(at,2)
		value = roundi((value-0x10000 if value>0x7fff else value)/ratio)
		result[at] = value>>8&0xff
		result[at+1] = value&0xff
	return result

func box(key:String,ratio:=0.0) -> StyleBox:
	var result := InkBox.new()
	result.picture = image(key)
	result.sides = piece(key).get("lat",result.sides)
	result.glow = piece(key).get("quang",result.glow)
	result.ratio = ratio
	return result

func rims() -> Array:
	return RIMS.map(func(key): return box(key,0.36))

# Hình bốn loại tiền, theo tên hình cũ.
func coins() -> Dictionary:
	var result := {}
	for key in COINS:
		result[key] = bound(COINS[key]) if key in BOUND else image(COINS[key])
	return result

func bound(key:String) -> Texture2D:
	var name := key+"_khoa"
	if not made.has(name):
		var result := BoundCoin.new()
		result.coin = image(key)
		result.lock = image("chung/khoa")
		made[name] = result if result.coin and result.lock else result.coin
	return made[name]

# Ruột của một thanh, đổ kín lòng khung frame. full là bề ngang của cả thanh.
func filling(key:String,full:float,flipped:=false,frame:="hud/thanh_khung") -> StyleBox:
	var result := box(key)
	result.frame = box(frame)
	result.hollow = HOLLOWS[frame]
	result.full = full
	result.flipped = flipped
	return result

func gauge(bar:ProgressBar,frame:String,key:String):
	bar.add_theme_stylebox_override("background",box(frame))
	bar.add_theme_stylebox_override("fill",filling(key,bar.size.x,bar.fill_mode==ProgressBar.FILL_END_TO_BEGIN,frame))

# Chỗ của khung tròn để lỗ của nó vừa khít một đĩa hình tâm center, đường kính diameter.
func around(key:String,center:Vector2,diameter:float) -> Rect2:
	var hole:Vector3 = HOLES[key]
	var extent:Vector2 = image(key).get_size()*diameter/(image(key).get_width()*hole.x)
	return Rect2(center-extent*Vector2(hole.y,hole.z),extent)

# Các món này trong một Theme, cho module con không được biết file này: icon và stylebox cùng tên món, bỏ tên nhóm.
func theme(names:Array) -> Theme:
	var result := Theme.new()
	result.default_font = font(TEXT)
	result.set_font("font","Button",font(TITLE))
	result.set_font("bold_font","RichTextLabel",heavy(TEXT))
	result.set_color("muc",KIND,INK)
	result.set_color("kem",KIND,CREAM)
	for key in names:
		result.set_icon(key.get_slice("/",1),KIND,image(key))
		result.set_stylebox(key.get_slice("/",1),KIND,box(key))
	return result

# Một Panel chỉ để nhìn, không nhận chạm.
func panel(key:String,area:Rect2,ratio:=0.0) -> Panel:
	var node := Panel.new()
	node.add_theme_stylebox_override("panel",box(key,ratio))
	return place(node,area)

func picture(key:String,area:Rect2,stretch:=TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var node := TextureRect.new()
	node.texture = image(key)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = stretch
	return place(node,area)

# Nền giấy, khung, biển tiêu đề và dây treo của một bảng, nằm dưới mọi thứ có sẵn trong bảng. area là chỗ của khung.
# cord là chỗ của dây treo so với mép trái khung, bảng sát mép màn hình thì kéo vào. plate là bề dài của biển, 0 thì không có biển. Trả về chữ trên biển.
func backdrop(window:Control,caption:String,area:Rect2,plate:=460.0,cord:=-14.0) -> Label:
	var heading := Label.new()
	heading.text = caption
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	write(heading,TITLE,44,CREAM)
	var sign := Rect2(area.position+Vector2((area.size.x-plate)/2,-20),Vector2(plate,82))
	var paper := picture("chung/nen",area.grow_individual(-20,-24,-20,-20),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	paper.clip_contents = true
	var layers := [paper,panel("chung/khung",area,0.5),panel("chung/bien_tieu_de",sign),place(heading,sign),
		picture("chung/day_treo",Rect2(area.position+Vector2(cord,82),Vector2(46,168)))]
	for part in layers.slice(2,4):
		part.visible = plate>0
	for i in layers.size():
		window.add_child(layers[i])
		window.move_child(layers[i],i)
	return heading

# Nền của một bảng nhỏ vẽ theo điểm hiện, không theo khung 2230x1080. brim là phần khung nhô ra quanh bảng: trái, trên, phải,
# dưới; mép trên nhô nhiều để biển tiêu đề không che nút. Trả về nền, bảng cũ bỏ nền của nó.
func sheet(window:Control,caption:String,brim:=[10,50,10,20],plate:=460.0) -> Control:
	ground(window,caption,Rect2(-brim[0],-brim[1],window.size.x+brim[0]+brim[2],window.size.y+brim[1]+brim[3]),plate)
	return window.get_child(0)

# Khung gỗ của một hộp hỏi và biển tiêu đề đè lên mép trên, đều nằm dưới mọi thứ có sẵn trong hộp. Trả về biển.
func dialog(frame:Panel,ratio:float,sign:Rect2) -> Panel:
	frame.add_theme_stylebox_override("panel",box("chung/khung_hop_thoai",ratio))
	var plate := panel("chung/bien_tieu_de",sign)
	frame.add_child(plate)
	frame.move_child(plate,0)
	return plate

# Hộp hỏi không có biển tiêu đề và chữ sát mép: khung vẽ rộng hơn hộp một chút.
func popup(frame:Panel):
	var style := box("chung/khung_hop_thoai",0.37)
	style.spread = [14,14,14,10]
	frame.add_theme_stylebox_override("panel",style)

# Biển dài theo tiêu đề, giữ nguyên tâm. Tiêu đề dài quá chỗ của nó thì chữ nhỏ dần.
func headline(plate:Panel,title:Label,least:float,points:int):
	plate.visible = not title.text.is_empty()
	var ends := plate.size.y*PLATE_ENDS
	var middle := plate.position.x+plate.size.x/2
	points = Fit.points(font(TITLE),title.text,Vector2(title.size.x-ends,INF),points,points/2,false)
	write(title,TITLE,points,CREAM)
	plate.size.x = maxf(least,font(TITLE).get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+ends)
	plate.position.x = middle-plate.size.x/2

# Thanh cuộn dọc hoặc ngang. Hình vẽ tràn ra hai bên, bề rộng của thanh giữ nguyên nên nội dung không bị dồn.
func scrollbar(bar:ScrollBar):
	var upright := bar is VScrollBar
	for row in [["scroll","chung/cuon_nen",6.0],["scroll_focus","chung/cuon_nen",6.0],["grabber","chung/cuon_num",16.0],
			["grabber_highlight","chung/cuon_num",16.0],["grabber_pressed","chung/cuon_num",16.0]]:
		var style:StyleBox = box(row[1],row[2]/piece(row[1]).cao)
		var spill:float = (row[2]-8)/2/style.ratio
		style.glow = [0,spill,0,spill]
		if upright:
			style.picture = upright_image(row[1])
			style.sides = [style.sides[1],style.sides[0],style.sides[3],style.sides[2]]
			style.glow = [spill,0,spill,0]
		style.set_content_margin_all(4)
		bar.add_theme_stylebox_override(row[0],style)

func upright_image(key:String) -> Texture2D:
	if not made.has(key+"|"):
		made[key+"|"] = blank(key,Vector2i(piece(key).cao,piece(key).rong),true)
	return made[key+"|"]

static func place(node:Control,area:Rect2) -> Control:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = area.position
	node.size = area.size
	return node

func write(node:Control,key:String,points:int,color:=INK):
	var rich := node is RichTextLabel
	node.add_theme_font_override("normal_font" if rich else "font",font(key))
	if rich:                                                 # chữ đậm, nghiêng server gửi cũng dùng font của bộ
		node.add_theme_font_override("italics_font",font(key))
		for style in ["bold_font","bold_italics_font"]:
			node.add_theme_font_override(style,heavy(key))
	resize(node,points)
	node.add_theme_color_override("default_color" if rich else "font_color",color)
	tail(node,points)

static func resize(node:Control,points:int):
	if node is RichTextLabel:
		Markup.resize(node,points)
	else:
		node.add_theme_font_size_override("font_size",points)

# Chừa chỗ cho nét cuối nhô ra: chữ căn phải và RichTextLabel cắt đúng ở mép ô. Đặt font và căn lề trước khi gọi, đổi sau thì gọi lại.
static func tail(node:Control,points:int):
	var framed := node.has_theme_stylebox_override("normal") and not node.get_theme_stylebox("normal") is StyleBoxEmpty
	if node is RichTextLabel and not framed or node is Label and node.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT:
		var spare := StyleBoxEmpty.new()
		spare.content_margin_right = ceilf(Fit.overhang(node.get_theme_font("normal_font" if node is RichTextLabel else "font"),points))
		node.add_theme_stylebox_override("normal",spare)

# Chữ sáng viền tối nằm trên cảnh game hoặc trên hình. Dòng của font này cao hơn font cũ nên nới ô đều trên dưới, chữ không lệch.
func caption(label:Label,points:int,color:=CREAM,key:=BRIGHT):
	write(label,key,points,color)
	label.add_theme_constant_override("outline_size",6)
	label.add_theme_color_override("font_outline_color",EDGE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var extra := maxf(0,font(key).get_height(points)-label.size.y)
	label.position.y -= extra/2+points*0.1                   # chữ của font này nằm thấp hơn giữa dòng
	label.size.y += extra

# Như caption() cho chỗ tự vẽ: một dòng chữ giữa bề ngang width, chân chữ ở left.y.
func inscribe(canvas:CanvasItem,text:String,left:Vector2,width:float,points:int,color:=CREAM):
	canvas.draw_string_outline(font(TITLE),left,text,HORIZONTAL_ALIGNMENT_CENTER,width,points,maxi(3,points/4),EDGE)
	canvas.draw_string(font(TITLE),left,text,HORIZONTAL_ALIGNMENT_CENTER,width,points,color)

# Như backdrop(), cho bảng đo theo màn 1280x720: hình của bộ vẽ ở cỡ 2/3, nằm dưới cả phần bảng tự vẽ. Trả về chữ trên biển.
func ground(window:Control,caption:String,area:Rect2,plate:=460.0) -> Label:
	var host := Control.new()
	window.add_child(host)
	window.move_child(host,0)
	place(host,Rect2(area.position,area.size*1.5))
	host.scale = Vector2.ONE*2/3
	host.show_behind_parent = true
	window.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	window.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	return backdrop(host,caption,Rect2(Vector2.ZERO,host.size),plate)

# Dòng chọn được của một danh sách. Mọi dòng dùng chung hai khung, danh sách dài không tạo thêm.
func row(node:Button):
	Motion.mark(node,"chung/dong_ds")
	for state in STATES+["disabled"]:
		var key := "chung/dong_ds_chon" if "pressed" in state else "chung/dong_ds"
		if not made.has(key+"#box"):
			made[key+"#box"] = box(key)
		node.add_theme_stylebox_override(state,made[key+"#box"])
	node.add_theme_stylebox_override("focus",StyleBoxEmpty.new())

# Ô nhập một dòng.
func entry(node:LineEdit,points:int):
	node.add_theme_font_override("font",font(TEXT))
	node.add_theme_font_size_override("font_size",points)
	for state in ["font_color","caret_color"]:
		node.add_theme_color_override(state,INK)
	node.add_theme_color_override("font_placeholder_color",Color(INK,0.5))
	for state in ["normal","read_only","focus"]:
		var field := box("chung/o_nhap") if state!="focus" else StyleBoxEmpty.new()
		for side in [SIDE_LEFT,SIDE_RIGHT]:
			field.set_content_margin(side,maxf(20,node.size.y*0.35))
		node.add_theme_stylebox_override(state,field)

# Nút có chữ. Co và sáng khi nhấn do button_audio.gd lo cho mọi nút, bị khóa thì đổi sang hình xám.
func button(node:Button,key:String,points:int,color:=CREAM):
	Motion.mark(node,key)
	write(node,TITLE,points,color)
	for state in STATES:
		node.add_theme_stylebox_override(state,box(key))
		if state!="normal":
			node.add_theme_color_override("font_%s_color"%state,color)
	node.add_theme_stylebox_override("disabled",box("chung/nut_khoa"))
	node.add_theme_color_override("font_disabled_color",CREAM)
	node.add_theme_color_override("font_focus_color",color)
	node.add_theme_stylebox_override("focus",StyleBoxEmpty.new())

# Nút bật tắt làm đầu trang, nằm ngang.
func tab(node:Button,points:int):
	button(node,"chung/tab_ngang",points,INK)
	for state in ["pressed","hover_pressed"]:
		node.add_theme_stylebox_override(state,box("chung/tab_ngang_chon"))

# Nút bật tắt xếp thành cột ở mép trái của bảng.
func side_tab(node:Button,points:int):
	button(node,"chung/tab_doc",points)
	for state in ["pressed","hover_pressed"]:
		node.add_theme_stylebox_override(state,box("chung/tab_doc_chon"))
		node.add_theme_color_override("font_%s_color"%state,INK)

# Hình nền của một dòng do container xếp chỗ. brim là phần hình nhô ra ngoài dòng, âm thì hụt vào.
func lining(node:Control,key:String,ratio:=0.0,brim:=0.0):
	var look := box(key,ratio)
	node.draw.connect(func(): node.draw_style_box(look,Rect2(Vector2.ZERO,node.size).grow(brim)))

# Nút hẹp trong hàng tự giãn theo chữ: giữ đúng cỡ cũ, chữ thu lại cho vừa. Hình chung/nut_nho không có hoa văn ở hai đầu.
func snug(node:Button):
	node.custom_minimum_size = node.get_combined_minimum_size()
	node.clip_text = true
	button(node,"chung/nut_nho",Fit.points(font(TITLE),node.text,node.custom_minimum_size-Vector2(16,0),21,14,false))

# Nút chỉ có hình, vẽ giữa vùng chạm với cỡ extent.
func symbol(node:Button,key:String,extent:float):
	Motion.mark(node,key)
	node.set_meta("vung",Vector2(extent,0))
	node.text = ""
	node.flat = true
	node.icon = image(key)
	node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_constant_override("icon_max_width",roundi(extent))
	node.add_theme_color_override("icon_disabled_color",Color(1,1,1,0.4))
	for state in STATES+["disabled","focus"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())

# Đường kẻ chia phần, ngang hoặc dọc theo chiều dài của area.
func rule(parent:Control,area:Rect2):
	var upright := area.size.y>area.size.x
	var line := panel("chung/duong_ke",Rect2(area.position,Vector2(area.size.y,area.size.x) if upright else area.size))
	if upright:
		line.position.x += area.size.x
		line.rotation = PI/2
	parent.add_child(line)

# Đổi một chữ có sẵn sang font của bộ, to hơn 1,2 lần nếu ô còn chỗ. Màu nhạt thành màu mực, màu đậm giữ sắc.
func relabel(node:Label,words:=node.text,largest:=roundi(node.get_theme_font_size("font_size")*1.2)):
	var points := Fit.points(font(TEXT),words,node.size,largest,12,node.autowrap_mode!=TextServer.AUTOWRAP_OFF)
	write(node,TEXT,points,tone(node.get_theme_color("font_color")))
	node.add_theme_constant_override("outline_size",0)
	node.add_theme_constant_override("line_spacing",-5)

# Ô vật phẩm lẻ, không nằm trong bag_slots.gd.
func cell(node:Button,chosen:=false):
	Motion.mark(node,RIMS[0])
	node.rims = RIMS.map(func(_key): return box("chung/o_dang_chon",0.36)) if chosen else rims()
	node.add_theme_font_override("font",font(BRIGHT))

# Hình dùng làm icon của ô chọn, vì Godot vẽ icon đó theo đúng cỡ hình. extent là chiều cao.
func icon(key:String,extent:int) -> Texture2D:
	var name := "%s@%d"%[key,extent]
	if not made.has(name):
		made[name] = blank(key,Vector2i(roundi(extent*image(key).get_size().aspect()),extent))
	return made[name]

# Ô chọn có chữ đứng cạnh. marks là hình lúc tắt và lúc bật: ô tròn, ô vuông có dấu hoặc công tắc.
func choice(node:Button,points:int,extent:int,color:=INK,marks:=["chung/o_tron","chung/o_tron_co"]):
	write(node,TEXT,points,color)
	node.add_theme_constant_override("outline_size",0)
	for state in STATES.slice(1)+["focus"]:
		node.add_theme_color_override("font_%s_color"%state,color)
	node.add_theme_color_override("font_disabled_color",Color(color,0.7))
	for i in 2:
		for name in ["radio_",""]:
			for ending in ["","_disabled"]:
				node.add_theme_icon_override(name+["unchecked","checked"][i]+ending,icon(marks[i],extent))

# Nút chọn từ danh sách xổ xuống.
func menu(node:OptionButton,points:int):
	write(node,TEXT,points)
	for state in STATES+["disabled","focus"]:
		var field := box("chung/o_nhap")
		field.content_margin_left = 20
		field.content_margin_right = 8
		node.add_theme_stylebox_override(state,field if state!="focus" else StyleBoxEmpty.new())
		node.add_theme_color_override("font_%s_color"%state,Color(INK,0.55) if state=="disabled" else INK)
	node.add_theme_icon_override("arrow",icon("chung/nut_mui_ten_xuong",roundi(node.size.y*0.7)))
	node.add_theme_constant_override("arrow_margin",8)
	var popup := node.get_popup()
	popup.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sheet := box("chung/khung_menu",0.4)
	for side in 4:
		sheet.set_content_margin(side,12)
	popup.add_theme_stylebox_override("panel",sheet)
	popup.add_theme_font_override("font",font(TEXT))
	popup.add_theme_font_size_override("font_size",points)
	for state in ["font_color","font_hover_color"]:
		popup.add_theme_color_override(state,CREAM)
	popup.add_theme_icon_override("radio_unchecked",icon("chung/o_tron",roundi(points*0.9)))
	popup.add_theme_icon_override("radio_checked",icon("chung/o_tron_co",roundi(points*0.9)))

# Thanh tiến độ có chữ ở giữa.
func progress(node:ProgressBar,words:Label,points:int):
	node.add_theme_stylebox_override("background",box("chung/tien_do_khung"))
	node.add_theme_stylebox_override("fill",box("chung/tien_do_ruot"))
	write(words,BRIGHT,points,CREAM)
	words.add_theme_color_override("font_outline_color",INK)
	words.add_theme_constant_override("outline_size",6)

static func tone(color:Color,yellow:=ACCENT) -> Color:
	return INK if color.s<0.4 else shade(color,yellow)

# Màu server hoặc game chọn cho nền tối: giữ sắc, hạ độ sáng tới khi đọc được trên giấy, đã đọc được thì để nguyên. Vàng hạ sáng thì thành màu ô liu,
# nên đổi sang màu nhấn của bộ; cam thì thành nâu, nên cũng có màu riêng. Trắng là chữ thường.
static func shade(color:Color,yellow:=ACCENT) -> Color:
	if contrast(color)>=CONTRAST:
		return color
	if color.s>0.3 and color.h>0.1 and color.h<0.19:
		return yellow
	if color.s>0.3 and color.h>0.04 and color.h<=0.1:
		return EMBER
	if color.s<0.1 and color.v>0.9:
		return INK
	while contrast(color)<CONTRAST and color.v>0:
		color.v -= 0.02
	return color

# Màu gắt trên giấy: bớt bão hòa, rồi hạ sáng cho chữ nhỏ vẫn đọc rõ. Đỏ giữ đậm hơn để còn ra màu đỏ.
static func calm(color:Color) -> Color:
	color.s = minf(color.s,0.62 if color.h<0.03 or color.h>0.95 else 0.55)
	while contrast(color)<CONTRAST+0.5 and color.v>0:
		color.v -= 0.02
	return color

# Ngược lại với shade(): màu nằm trên nền mực thì sáng dần tới khi đọc được.
static func lift(color:Color) -> Color:
	while contrast(color,SLATE)<CONTRAST:
		color = color.lightened(0.1)
	return color

static func contrast(color:Color,ground:=PAPER) -> float:
	var levels := [color,ground].map(func(tone): return tone.srgb_to_linear().get_luminance()+0.05)
	return levels.max()/levels.min()

static func on_paper(bbcode:String,yellow:=ACCENT) -> String:
	var result := ""
	var offset := 0
	for tag in tints.search_all(bbcode):
		result += bbcode.substr(offset,tag.get_start()-offset)+"[color=#%s]"%shade(Color.from_string(tag.get_string(1),INK),yellow).to_html()
		offset = tag.get_end()
	return result+bbcode.substr(offset)
