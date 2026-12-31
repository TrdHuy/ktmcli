extends RefCounted
# Hình, font và màu của khung chi tiết (KiemTheMobile#447). Mỗi món mới thiếu trong gói thì riêng món đó có kiểu thay thế, nên thẻ luôn vẽ được:
# hình mới, không có thì hình cũ của bộ Thủy Mặc, chưa có bộ hình thì khung phẳng.
const Kit = preload("kit.gd")
const Markup = preload("markup.gd")
const FRAME := "chung/the_khung"
const HEAD := "chung/the_dau"
const HILLS := "chung/the_nui"
const RIBBON := "chung/the_hien_tai"
const RIM := "chung/the_vien"                                 # chỉ viền, vẽ sau nền mực để nút thắt ở góc không bị che
# Vai trò của chữ. Ba vai trò đầu cũng là khóa font trong gói.
const TEXT := "font/ChiTangBong-The"                         # thường: nội dung, mô tả, nhãn viên
const SECTION := "font/ChiTangBong-TheMuc"                   # đậm, đứng thẳng: tiêu đề mục
const VALUE := "font/ChiTangBong-TheDam"                     # nghiêng đậm: tên món, giá trị, tài phú, mức cường hóa, giá
const TAG := "nhan"                                          # viên nhãn: font của các bảng, gói không có thì như TEXT
const ART := 1/1.5                                           # các hình the_* vẽ gấp rưỡi cỡ hiện
# Cỡ chữ theo font riêng của thẻ, và theo font cũ khi gói chưa có font đó. Font cũ có chữ thường thấp hơn nên cần cỡ lớn hơn.
const SIZES := {"name":[32,42],"least":[28,36],"forge":[36,42],"text":[32,34],"heading":[32,36],"wealth":[38,38],"tag":[24,34],"face":[30,30],"price":[28,34],"ribbon":[24,28]}
const SHEET := Color("e8dcc3")                               # nền thẻ và mực khi chưa có hình
const NAVY := Color("173a5e")
const BETTER := Color("17701c")
const WORSE := Color("a8201a")
# Tên hình, rồi khung phẳng thay thế: nền, viền, bo góc.
const PLATES := {"tag":["chung/the_nhan",Color(1,1,1,0.18),Color("b9a37c"),22],"type":["chung/the_nhan_loai",Color("2f6b58"),Color("234f42"),22],
	"strip":["chung/the_dai_muc",Color(0.09,0.15,0.2,0.09),Color.TRANSPARENT,21],"compare":["chung/the_so_sanh",Color(0.45,0.62,0.35,0.2),Color.TRANSPARENT,10],
	"price":["chung/the_gia",Color(0.95,0.86,0.66,0.55),Color("cbb58a"),30],"head":[HEAD,Kit.SLATE,Color("b9a37c"),4]}
const ICONS := {"wealth":"tai_phu","require":"yeu_cau","suited":"dung_cho","basic":"co_ban","attributes":"thuoc_tinh","mount":"thuoc_tinh",
	"book":"thuoc_tinh","compare":"so_sanh","hidden":"an","set":"bo","enhance":"cuong_hoa","signet":"cuong_hoa","skill":"ky_nang",
	"formation":"ky_nang","refine":"phan_giai","expiry":"khac","intro":"mo_ta"}
# Hình của giá theo đơn vị tiền.
const COINS := ["chung/bac","chung/bac","chung/dong","chung/dong"]
const PROBE := "ỂỖẮỰgỵjặ(,"                                  # các chữ cao nhất và thấp nhất của tiếng Việt
const ALPHABET := "aàảãáạăằẳẵắặâầẩẫấậbcdđeèẻẽéẹêềểễếệfghiìỉĩíịjklmnoòỏõóọôồổỗốộơờởỡớợpqrstuùủũúụưừửữứựvwxyỳỷỹýỵzABCDĐEÊGHIKLMNOÔƠPQRSTUƯVXY0123456789+-–%.,:/()[] "+PROBE
const KEEP := 600                                            # số chữ đã dựng được giữ lại
static var spans := RegEx.create_from_string("\\[(/?)([a-z]+)(?:=([^\\]]+))?\\]")
var kit = null
var face:Font                                                # font của các bảng
# Giữ lại giữa các lần mở: khung, chữ đã dựng, phần nhô của chữ.
var plates := {}
var made := {}
var inks := {}

func _init(pieces=null,letters:Font=null):
	kit = pieces
	face = letters

# Gọi trước mọi hình của thẻ để kit.gd giải nén dần ở luồng nền, lần mở thẻ đầu tiên khỏi chờ.
func warm():
	for name in PLATES:
		plate(name)
	for kind in ICONS:
		icon(kind)
	for key in COINS+Kit.RIMS:
		picture(key)
	for kind in ["text","heading"]:
		ink(kind)

# Nét của mọi chữ thẻ hay dùng, để dựng trước từng ít một: [font, cỡ, số hiệu nét, là nét cuối của cỡ đó]. Lấy từ cuối danh sách. Dựng lúc mở
# thẻ thì khung đó khựng.
func glyphs() -> Array:
	var server := TextServerManager.get_primary_interface()
	var result := []
	for row in [[TEXT,"text"],[TAG,"tag"],[SECTION,"heading"],[VALUE,"text"],[VALUE,"price"],[VALUE,"wealth"],[VALUE,"forge"]]:
		var size := points(row[1])
		var alphabet:String = "+-0123456789.%() "+PROBE if row[1] in ["wealth","forge"] else ALPHABET
		var first := true
		for glyph in server.shaped_text_get_glyphs(shaped(alphabet,row[0],size).get_rid()):
			if glyph.font_rid.is_valid():
				result.append([glyph.font_rid,Vector2i(glyph.font_size,0),glyph.index,first])
				first = false
	return result

func picture(key:String) -> Texture2D:
	return kit.image(key) if kit else null

func icon(kind:String) -> Texture2D:
	return picture("chung/muc_"+ICONS[kind]) if ICONS.has(kind) else null

func points(role:String) -> int:
	if role=="tag" and face:
		role = "face"
	return SIZES[role][0 if kit and kit.font(TEXT) and kit.font(VALUE) else 1]

# Khung mới tách phần mực ra hình riêng. Khung cũ có sẵn mực trên đầu.
func modern() -> bool:
	return kit==null or picture(FRAME)!=null

func frame() -> StyleBox:
	if not kit:
		return flat(SHEET,Color("8a7350"),8,3)
	return kit.box(FRAME,ART) if modern() else kit.box("chung/khung_chi_tiet",1.0)

func plate(name:String) -> StyleBox:
	if not plates.has(name):
		var row:Array = PLATES[name]
		plates[name] = kit.box(row[0],ART) if picture(row[0]) else flat(row[1],row[2],row[3],0 if row[2]==Color.TRANSPARENT else 2)
	return plates[name]

static func flat(ground:Color,edge:Color,corner:int,border:int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ground
	style.border_color = edge
	style.set_corner_radius_all(corner)
	style.set_border_width_all(border)
	return style

# Gói chưa có font của vai trò nào thì vai trò đó dùng font đang có: tiêu đề mục lùi về kiểu nghiêng đậm, rồi mới tới font cũ của bộ.
func font(role:String) -> Font:
	if role==TAG:
		return face if face else font(TEXT)
	if not kit:
		return ThemeDB.fallback_font
	for key in [role,VALUE] if role==SECTION else [role]:
		if kit.font(key):
			return kit.font(key)
	return kit.font(kit.TEXT) if role==TEXT else kit.heavy(kit.TEXT)

func write(node:Control,role:String,points:int,color:Color):
	var letters := font(role)
	if node is RichTextLabel:
		for style in ["normal_font","bold_font","italics_font","bold_italics_font"]:
			node.add_theme_font_override(style,letters)
		Markup.resize(node,points)
		node.add_theme_color_override("default_color",color)
	else:
		node.add_theme_font_override("font",letters)
		node.add_theme_font_size_override("font_size",points)
		node.add_theme_color_override("font_color",color)

# Một đoạn chữ cùng font, cùng cỡ. Dựng một lần, lần mở sau dùng lại.
func shaped(text:String,role:String,size:int) -> TextLine:
	var key := [text,role,size]
	if not made.has(key):
		if made.size()>=KEEP:
			made.clear()
		var line := TextLine.new()
		line.add_string(text,font(role),size)
		made[key] = line
	return made[key]

func breadth(text:String,role:String,size:int) -> float:
	return shaped(text,role,size).get_line_width()+Kit.Fit.overhang(font(role),size)

func span(row:Array,role:String,size:int) -> float:
	return row.reduce(func(sum,run): return sum+shaped(run[0],role,size).get_line_width(),0.0)+Kit.Fit.overhang(font(role),size)

# Phần nhìn thấy trên và dưới đường chân chữ, đo từ nét của chính font: dấu trên cao và chân g, y, dấu nặng. Thêm một điểm cho nét nhòe.
func ink_at(role:String,size:int) -> Vector2:
	var key := [role,size]
	if not inks.has(key):
		var server := TextServerManager.get_primary_interface()
		var extent := Vector2.ZERO
		for glyph in server.shaped_text_get_glyphs(shaped(PROBE,role,size).get_rid()):
			if not glyph.font_rid.is_valid():
				continue
			for point in server.font_get_glyph_contours(glyph.font_rid,glyph.font_size,glyph.index).get("points",[]):
				extent = Vector2(maxf(extent.x,-point.y),maxf(extent.y,point.y))
		inks[key] = extent.ceil()+Vector2.ONE if extent!=Vector2.ZERO else Vector2(font(role).get_ascent(size),font(role).get_descent(size))
	return inks[key]

# Chiều cao chữ hoa, để đặt chữ giữa viên nhãn: canh theo dấu và chân chữ thì chữ trông bị lệch.
func capital(role:String,size:int) -> float:
	var key := ["H",role,size]
	if not inks.has(key):
		var server := TextServerManager.get_primary_interface()
		var tall := 0.0
		for glyph in server.shaped_text_get_glyphs(shaped("H",role,size).get_rid()):
			for point in server.font_get_glyph_contours(glyph.font_rid,glyph.font_size,glyph.index).get("points",[]):
				tall = maxf(tall,-point.y)
		inks[key] = tall if tall>0 else font(role).get_ascent(size)*0.7
	return inks[key]

# Phần nhô lớn nhất của một cỡ chữ. Không nêu vai trò thì tính cả chữ thường lẫn chữ giá trị, vì hai kiểu nằm chung một hàng.
func ink(kind:String,role:="") -> Vector2:
	var both := [role] if role else [TEXT,VALUE]
	return both.reduce(func(sum,next): return sum.max(ink_at(next,points(kind))),Vector2.ZERO)

# Chữ có thẻ màu thành các đoạn [chữ, màu], đã chỉnh màu cho giấy.
static func runs(text:String,base:Color) -> Array:
	if not "<" in text:
		return [[text,base]]
	var source := words(text)
	var result := []
	var colors := [base]
	var offset := 0
	for tag in spans.search_all(source):
		var before := source.substr(offset,tag.get_start()-offset)
		if tag.get_string(2)=="lb":                            # dấu ngoặc vuông của chính câu chữ
			before += "["
		if before:
			result.append([before,colors[-1]])
		offset = tag.get_end()
		if tag.get_string(2)=="color":
			if tag.get_string(1)=="":
				colors.append(Color.from_string(tag.get_string(3),base))
			elif colors.size()>1:
				colors.pop_back()
	if offset<source.length():
		result.append([source.substr(offset),colors[-1]])
	return result

# Chia các đoạn thành hàng vừa bề ngang room. Câu vừa một hàng thì giữ nguyên đoạn.
func wrap(source:Array,role:String,size:int,room:float) -> Array:
	var single := not source.any(func(run): return "\n" in run[0])
	if single and span(source,role,size)<=room:
		return [source]
	var letters := font(role)
	var spare := room-Kit.Fit.overhang(letters,size)
	# Một từ có thể gồm nhiều đoạn khác màu, như "+85%" rồi dấu phẩy: chỉ ngắt sau khoảng trắng.
	var units := [[]]
	for run in source:
		var paragraphs:PackedStringArray = run[0].split("\n")
		for i in paragraphs.size():
			if i>0:
				units.append_array([null,[]])
			var pieces := paragraphs[i].split(" ")
			for j in pieces.size():
				var last := j==pieces.size()-1
				if pieces[j] or not last:
					units[-1].append([pieces[j]+("" if last else " "),run[1]])
				if not last:
					units.append([])
	var measure := func(text:String) -> float: return letters.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var rows := [[]]
	var x := 0.0
	for unit in units:
		if unit==null:
			rows.append([])
			x = 0.0
			continue
		var text := "".join(unit.map(func(run): return run[0]))
		if x>0 and x+measure.call(text.strip_edges(false,true))>spare:
			rows.append([])
			x = 0.0
		x += measure.call(text)
		for run in unit:
			var row:Array = rows[-1]
			if row and row[-1][1]==run[1]:
				row[-1][0] += run[0]
			else:
				row.append(run)
	return rows

# Màu thuộc tính trên giấy. Vàng thành nâu vàng chứ không thành đỏ, vì đỏ ở đây là chưa đạt yêu cầu.
static func tone(color:Color) -> Color:
	return Kit.shade(color,Kit.GOLD)

static func words(text:String) -> String:
	return Kit.on_paper(Markup.colors(text),Kit.GOLD)
