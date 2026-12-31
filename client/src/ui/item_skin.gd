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
# Ba vai trò của chữ, cũng là khóa font trong gói.
const TEXT := "font/ChiTangBong-The"                         # thường: nội dung, mô tả, nhãn viên
const SECTION := "font/ChiTangBong-TheMuc"                   # đậm, đứng thẳng: tiêu đề mục
const VALUE := "font/ChiTangBong-TheDam"                     # nghiêng đậm: tên món, giá trị, tài phú, mức cường hóa, giá
const ART := 1/1.5                                           # các hình the_* vẽ gấp rưỡi cỡ hiện
# Cỡ chữ theo font riêng của thẻ, và theo font cũ khi gói chưa có font đó. Font cũ có chữ thường thấp hơn nên cần cỡ lớn hơn.
const SIZES := {"name":[40,42],"least":[29,36],"forge":[40,42],"text":[32,34],"heading":[32,36],"wealth":[38,38],"tag":[27,34],"ribbon":[25,28]}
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
var kit = null

func _init(pieces=null):
	kit = pieces

func picture(key:String) -> Texture2D:
	return kit.image(key) if kit else null

func icon(kind:String) -> Texture2D:
	return picture("chung/muc_"+ICONS[kind]) if ICONS.has(kind) else null

func points(role:String) -> int:
	return SIZES[role][0 if kit and kit.font(TEXT) and kit.font(VALUE) else 1]

# Khung mới tách phần mực ra hình riêng. Khung cũ có sẵn mực trên đầu.
func modern() -> bool:
	return kit==null or picture(FRAME)!=null

func frame() -> StyleBox:
	if not kit:
		return flat(SHEET,Color("8a7350"),8,3)
	return kit.box(FRAME,ART) if modern() else kit.box("chung/khung_chi_tiet",1.0)

func plate(name:String) -> StyleBox:
	var row:Array = PLATES[name]
	if picture(row[0]):
		return kit.box(row[0],ART)
	return flat(row[1],row[2],row[3],0 if row[2]==Color.TRANSPARENT else 2)

static func flat(ground:Color,edge:Color,corner:int,border:int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ground
	style.border_color = edge
	style.set_corner_radius_all(corner)
	style.set_border_width_all(border)
	return style

# Gói chưa có font của vai trò nào thì vai trò đó dùng font đang có: tiêu đề mục lùi về kiểu nghiêng đậm, rồi mới tới font cũ của bộ.
func font(role:String) -> Font:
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

func breadth(text:String,role:String,points:int) -> float:
	var letters := font(role)
	return letters.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+Kit.Fit.overhang(letters,points)

# Màu thuộc tính trên giấy. Vàng thành nâu vàng chứ không thành đỏ, vì đỏ ở đây là chưa đạt yêu cầu.
static func tone(color:Color) -> Color:
	return Kit.shade(color,Kit.GOLD)

static func words(text:String) -> String:
	return Kit.on_paper(Markup.colors(text),Kit.GOLD)
