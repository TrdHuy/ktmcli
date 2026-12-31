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

# Thẻ nằm ngang ở đầu khung giấy: đang chọn là nền giấy viền vàng, còn lại là nền mực (KiemTheMobile#433).
static func top_tab(node:Button,theme:Theme,active:bool):
	var key := "the_ngang" if theme.has_stylebox("the_ngang",KIND) else "nhan_nho"
	if active:
		key = "the_ngang_chon" if key=="the_ngang" else "nut_phu"
	button(node,theme,key,ink(theme) if active else cream(theme))

# Khung giấy của ba thẻ. Khung góc ngọc có viền rộng hơn nên lấy thêm chỗ quanh cùng phần ruột.
static func card(node:Panel,theme:Theme,high:float):
	var jade := theme.has_stylebox("khung_dang_nhap",KIND)
	node.add_theme_stylebox_override("panel",box(theme,"khung_dang_nhap" if jade else "khung_hop_thoai"))
	node.position = Vector2(-430,-330) if jade else Vector2(-392,-318)
	node.size = Vector2(860,high+24) if jade else Vector2(784,high)

# Nút chỉ có chữ gạch chân, đặt trên giấy.
static func link(node:Button,theme:Theme):
	for state in STATES+["disabled"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in COLORS:
		node.add_theme_color_override(state,ink(theme))
	node.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	node.draw.connect(func():
		var points := node.get_theme_font_size("font_size")
		var wide := node.get_theme_font("font").get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
		var y := node.size.y/2+points*0.56
		node.draw_line(Vector2(node.size.x-wide,y),Vector2(node.size.x,y),ink(theme),2,true))

# Con mắt ở cuối ô mật khẩu. Gói chưa có hình thì ô giữ như cũ.
static func eye(node:LineEdit,theme:Theme):
	if not theme.has_icon("mat_an",KIND) or not theme.has_icon("mat_hien",KIND):
		return
	var press := Button.new()
	press.focus_mode = Control.FOCUS_NONE
	press.accessibility_name = "Hiện mật khẩu"
	press.size = Vector2(92,node.size.y)
	press.position = Vector2(node.size.x-100,0)
	for state in STATES+["disabled"]:
		press.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	press.pressed.connect(func():
		node.secret = not node.secret
		press.queue_redraw())
	press.draw.connect(func():
		var picture := image(theme,"mat_an" if node.secret else "mat_hien")
		var extent := picture.get_size()*60/maxf(picture.get_width(),picture.get_height())
		press.draw_texture_rect(picture,Rect2(press.size/2-extent/2,extent),false))
	node.text_changed.connect(func(text:String): press.visible = press.visible or text.is_empty())
	node.set_meta("eye",press)
	node.add_child(press)
	node.get_theme_stylebox("normal").content_margin_right = 104

# Điền chữ và che lại mật khẩu. Mật khẩu máy đã nhớ thì không cho xem, tới khi người chơi xóa hết để gõ lại.
static func blind(node:LineEdit,text:=""):
	node.text = text
	node.secret = true
	if node.has_meta("eye"):
		var press:Button = node.get_meta("eye")
		press.visible = text.is_empty()
		press.queue_redraw()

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
