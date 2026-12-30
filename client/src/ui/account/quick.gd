extends "contract/quick.gd"
# Thẻ "Tài khoản nhanh". Chỉ có khi ui đưa bộ hình; không có thì thẻ trống và không chặn chạm.
const Ink = preload("ink.gd")
const Art = preload("controls.gd")
const WIDE := 330.0
const TALL := 92.0
const STEP := 100.0
const MOST := 4                                          # hơn thì cuộn
var card := Control.new()
var frame := Panel.new()
var title := Label.new()
var scroll := ScrollContainer.new()
var stack := Control.new()
var more := Button.new()
var rows := []
var lines := {}                                          # user -> nút của dòng
var bins := {}                                           # user -> dấu × của dòng
var waiting := ""
var chosen := ""
var turn := 0.0
var events := []

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	card.mouse_filter = MOUSE_FILTER_IGNORE
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(card)
	for node in [frame,title,scroll,more]:
		card.add_child(node)
	scroll.add_child(stack)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	title.text = "Tài khoản nhanh"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
	more.focus_mode = FOCUS_NONE
	more.accessibility_name = "Thêm tài khoản"
	more.pressed.connect(func(): events.append({"op":"add_account"}))
	card.hide()

func layout(view:Vector2) -> void:
	size = view
	Art.layout(card,view)
	if theme and not card.visible:
		dress()

func dress():
	card.show()
	frame.add_theme_stylebox_override("panel",Ink.box(theme,"khung_tai_khoan" if theme.has_stylebox("khung_tai_khoan",Ink.KIND) else "khung_menu"))
	title.add_theme_font_size_override("font_size",32)
	title.add_theme_color_override("font_color",Ink.cream(theme))
	Ink.button(more,theme,"the_nv_moi",Ink.cream(theme))
	write(more,func(): return [more.accessibility_name,111,45,25])
	arrange()

func arrange():
	var tall := STEP*mini(rows.size(),MOST)
	frame.position = Vector2(-806,-272)
	frame.size = Vector2(WIDE+70,86+tall+TALL+20)
	title.position = frame.position+Vector2(0,28)
	title.size = Vector2(frame.size.x,44)
	scroll.position = frame.position+Vector2(35,86)
	scroll.size = Vector2(WIDE,tall)
	scroll.visible = not rows.is_empty()
	stack.custom_minimum_size = Vector2(WIDE,STEP*rows.size())
	more.position = frame.position+Vector2(35,86+tall)
	more.size = Vector2(WIDE,TALL-14)

func show_accounts(next:Array,_factions:Dictionary) -> void:
	rows = next
	lines = {}
	bins = {}
	for node in stack.get_children():
		node.free()
	for i in rows.size():
		add_row(rows[i],i)
	arrange()
	paint()

func add_row(row:Dictionary,i:int):
	var line := Button.new()
	line.focus_mode = FOCUS_NONE
	line.accessibility_name = row.user
	line.position = Vector2(0,STEP*i)
	line.size = Vector2(WIDE,TALL)
	line.pressed.connect(func():
		chosen = row.user
		paint()
		events.append({"op":"login_saved" if row.ready else "type_password","user":row.user}))
	stack.add_child(line)
	lines[row.user] = line
	bins[row.user] = bin(row.user,line)
	write(line,func(): return [row.user,111,41,26])
	write(line,func(): return ["Đang đăng nhập…" if waiting==row.user else last(row),111,69,19])
	line.draw.connect(func():
		if not theme:
			return
		line.draw_texture_rect(Ink.image(theme,"gioi_nu" if row.get("sex",0)==1 else "gioi_nam"),Rect2(18,9,74,74),false)
		if waiting==row.user:
			var color:Color = line.get_theme_color("font_color")
			line.draw_arc(Vector2(WIDE-36,TALL/2),15,0,TAU,40,Color(color,0.25),5,true)
			line.draw_arc(Vector2(WIDE-36,TALL/2),15,turn,turn+TAU*0.3,20,color,5,true))

# Dấu × nằm cạnh nút dòng chứ không ở trong nó: nút ở vùng cuộn cho chạm đi tiếp lên cha (swipe_scroll.gd), một cú chạm sẽ vừa xóa vừa đăng nhập.
func bin(user:String,line:Button) -> Button:
	var node := Button.new()
	node.focus_mode = FOCUS_NONE
	node.accessibility_name = "Xóa "+user
	node.position = line.position+Vector2(WIDE-72,0)
	node.size = Vector2(72,TALL)
	for state in Ink.STATES+["disabled"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	node.draw.connect(func():
		for arm in [Vector2(9,9),Vector2(9,-9)]:
			node.draw_line(node.size/2-arm,node.size/2+arm,Color(line.get_theme_color("font_color"),0.75),3,true))
	node.pressed.connect(func(): events.append({"op":"forget_account","user":user}))
	stack.add_child(node)
	return node

# Lần chơi gần nhất. Dịch vụ chỉ có một máy chủ thì không gửi tên máy chủ (KiemTheMobile#433), khi đó hiện nhân vật.
static func last(row:Dictionary) -> String:
	if row.get("server",""):
		return row.server
	return "%s · Cấp %d"%[row.name,row.get("level",1)] if row.get("name","") else "Chưa vào game"

# Một dòng chữ trong nút, dài quá thì cắt. what trả [chữ, x, chân chữ, cỡ].
func write(node:Button,what):
	node.draw.connect(func():
		var row:Array = what.call()
		node.draw_string(theme.get_font("font","Button") if theme else node.get_theme_font("font"),Vector2(row[1],row[2]),row[0],
			HORIZONTAL_ALIGNMENT_LEFT,WIDE-54-row[1],row[3],node.get_theme_color("font_color"),TextServer.JUSTIFICATION_NONE))

func paint():
	if not theme:
		return
	for user in lines:
		var line:Button = lines[user]
		var lit:bool = user==(waiting if waiting else chosen)
		Ink.button(line,theme,"the_nv_chon" if lit else "the_nv",Ink.ink(theme) if lit else Ink.cream(theme))
		var key := "the_nv_chon" if lit else "the_nv"
		line.add_theme_stylebox_override("disabled",Ink.box(theme,key))
		line.disabled = waiting!=""
		line.modulate.a = 0.45 if waiting and waiting!=user else 1.0
		bins[user].visible = waiting==""
		line.queue_redraw()
	more.add_theme_stylebox_override("disabled",Ink.box(theme,"the_nv_moi"))
	more.disabled = waiting!=""
	more.modulate.a = 0.45 if waiting else 1.0

func set_waiting(user:String) -> void:
	if waiting==user:
		return
	waiting = user
	paint()

func _process(dt:float):
	if waiting and lines.has(waiting):
		turn = fmod(turn+dt*5,TAU)
		lines[waiting].queue_redraw()

func drain() -> Array:
	var result := events
	events = []
	return result
