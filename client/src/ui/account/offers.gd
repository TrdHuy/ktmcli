# Các nút của ảnh mẫu mà game chưa có chức năng (KiemTheMobile#433): bấm vào thì báo "Sắp có".
extends Control
const Ink = preload("ink.gd")
const SOCIAL := {"dn_google":"Google","dn_apple":"Apple","dn_facebook":"Facebook","dn_tay_cam":"Tay cầm"}
const SIDE := {"thoi_thong_bao":"Thông báo","thoi_ho_tro":"Hỗ trợ","thoi_cai_dat":"Cài đặt"}
const CELL := 88.0
const STEP := 128.0
const PLATE := 0.87                                      # giữa biển chữ dưới nút thoi, theo chiều cao hình
var note := Label.new()
var left := 0.0

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE

# true khi có hàng đăng nhập nhanh, để thẻ chừa chỗ. Gói cũ chưa có hình thì không có nút.
func dress(theme:Theme) -> bool:
	var social := SOCIAL.keys().filter(func(key): return theme.has_icon(key,Ink.KIND))
	for i in social.size():
		press(theme,social[i],SOCIAL[social[i]],Rect2((i-(social.size()-1)/2.0)*STEP-CELL/2,284,CELL,CELL))
	if social:
		var title := Label.new()
		title.text = "Đăng nhập nhanh"
		title.mouse_filter = MOUSE_FILTER_IGNORE
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size",31)
		title.add_theme_color_override("font_color",Ink.ink(theme))
		title.position = Vector2(-300,230)
		title.size = Vector2(600,46)
		title.draw.connect(func():
			for x in [0.0,430.0]:
				title.draw_line(Vector2(x,24),Vector2(x+170,24),Ink.ink(theme),2,true))
		add_child(title)
	var side := SIDE.keys().filter(func(key): return theme.has_icon(key,Ink.KIND))
	for i in side.size():
		var node := press(theme,side[i],SIDE[side[i]],Rect2(462,-262+i*196,154,165))
		node.draw.connect(func():
			var font := theme.get_font("font","Button")
			node.draw_string(font,Vector2(0,165*PLATE+7),SIDE[side[i]],HORIZONTAL_ALIGNMENT_CENTER,154,22,Ink.cream(theme)))
	note.hide()
	note.mouse_filter = MOUSE_FILTER_IGNORE
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size",31)
	note.add_theme_color_override("font_color",Ink.cream(theme))
	note.add_theme_stylebox_override("normal",Ink.box(theme,"khung_menu"))
	note.position = Vector2(-240,398)
	note.size = Vector2(480,76)
	add_child(note)
	return not social.is_empty()

func press(theme:Theme,key:String,text:String,area:Rect2) -> Button:
	var node := Button.new()
	node.focus_mode = FOCUS_NONE
	node.accessibility_name = text
	node.position = area.position
	node.size = area.size
	for state in Ink.STATES+["disabled"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	node.draw.connect(func(): node.draw_texture_rect(Ink.image(theme,key),Rect2(Vector2.ZERO,area.size),false))
	node.pressed.connect(tell.bind(text))
	add_child(node)
	return node

# Đang đăng nhập thì không bấm được: trên giấy thì mờ, nút thoi nằm trên tranh nên tối đi thay vì trong suốt.
func lock(value:bool):
	for node in get_children():
		if node!=note:
			var idle := Color(0.55,0.55,0.55) if node.position.x>400 else Color(1,1,1,0.45)
			node.modulate = idle if value else Color.WHITE
		if node is Button:
			node.disabled = value

func tell(text:String):
	note.text = text+": sắp có"
	note.show()
	left = 2.0

func _process(dt:float):
	if note.visible:
		left -= dt
		note.visible = left>0
