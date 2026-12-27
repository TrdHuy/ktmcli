extends RefCounted
# Bộ hình Thủy Mặc của account (KiemTheMobile#315). ui đặt sẵn trong thuộc tính theme của Entry, Access và Servers: mỗi món là một icon và
# một stylebox cùng tên, kiểu KIND. Không có theme thì các màn giữ hình cũ.
const KIND := "ThuyMac"
const STATES := ["normal","hover","pressed","hover_pressed","focus"]
const COLORS := ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_disabled_color"]

static func image(theme:Theme,key:String) -> Texture2D:
	return theme.get_icon(key,KIND)

static func box(theme:Theme,key:String) -> StyleBox:
	return theme.get_stylebox(key,KIND)

static func ink(theme:Theme) -> Color:
	return theme.get_color("muc",KIND)

static func cream(theme:Theme) -> Color:
	return theme.get_color("kem",KIND)

static func button(node:Button,theme:Theme,key:String,color:Color):
	for state in STATES:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="focus" else box(theme,key))
	node.add_theme_stylebox_override("disabled",box(theme,"nut_khoa"))
	for state in COLORS:
		node.add_theme_color_override(state,color)
	# Nền mực và nền màu có vân sáng nên chữ sáng cần viền. Chữ mực trên giấy thì không.
	node.add_theme_color_override("font_outline_color",ink(theme))
	node.add_theme_constant_override("outline_size",0 if color==ink(theme) else 6)

# Thẻ bên trái bảng, đầu thẻ có chùm tua ngọc nên chữ lùi vào.
static func tab(node:Button,theme:Theme,active:bool):
	var key := "tab_doc_chon" if active else "tab_doc"
	box(theme,key).content_margin_left = 52
	button(node,theme,key,ink(theme) if active else cream(theme))

# Nút hình cũ có chữ nằm sẵn trong hình. Hình mới là tấm nền trơn, chữ vẽ đè lên và to theo nút.
static func plate(node:TextureButton,theme:Theme,key:String,text:String):
	node.accessibility_name = text
	node.draw.connect(func():
		node.draw_style_box(box(theme,key),Rect2(Vector2.ZERO,node.size))
		caption(node,theme,text,node.size.y*0.63,roundi(node.size.y*0.46)))

# Một dòng chữ giữa nút, chân chữ ở y.
static func caption(node:Control,theme:Theme,text:String,y:float,points:int):
	var font := theme.get_font("font","Button")
	node.draw_string_outline(font,Vector2(0,y),text,HORIZONTAL_ALIGNMENT_CENTER,node.size.x,points,maxi(2,points/6),ink(theme))
	node.draw_string(font,Vector2(0,y),text,HORIZONTAL_ALIGNMENT_CENTER,node.size.x,points,cream(theme))

# Ô nhập có hình ở đầu ô.
static func field(node:LineEdit,theme:Theme,key:=""):
	var frame := box(theme,"o_nhap_toi")
	frame.content_margin_left = 96
	frame.content_margin_right = 40
	for state in ["normal","read_only"]:
		node.add_theme_stylebox_override(state,frame)
	node.add_theme_color_override("font_color",cream(theme))
	node.add_theme_color_override("caret_color",cream(theme))
	if key:
		var picture := image(theme,key)
		var extent := picture.get_size()*50/maxf(picture.get_width(),picture.get_height())
		node.draw.connect(func(): node.draw_texture_rect(picture,Rect2(Vector2(58,node.size.y/2)-extent/2,extent),false))
