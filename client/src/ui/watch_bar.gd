# Dòng trạng thái và nút điều khiển bot trên trang xem (KiemTheMobile#295), nằm giữa mép trên để không che nhân vật.
extends Control

const Watch = preload("../../libs/gamedata/src/module.gd").Watch
const Grip = Watch.Grip
# Quyền -> [chữ trạng thái, chữ nút, thao tác]. Không có nút thì để trống.
const FACES := {
	Grip.BOT: ["","Điều khiển","control_take"],
	Grip.ASKING: ["Đang chờ bot dừng tay…","Hủy","control_return"],
	Grip.MINE: ["Bạn đang điều khiển","Trả lại cho bot","control_return"],
	Grip.OTHER: ["Người khác đang điều khiển","",""],
	Grip.RETURNING: ["Đang trả lại cho bot…","",""],
}
# Đang xin mà có câu báo kèm theo là lúc mất kết nối, không phải chờ bot.
const RECONNECTING := "Đang nối lại…"
const COLORS := {Grip.BOT:Color("2f9e55"),Grip.ASKING:Color("5b6470"),Grip.MINE:Color("2a5fbf")}
const STATUS := Color("9c3a14")
const BUTTON := Vector2(240,50)
const LINE := 34.0
# Chừa chỗ cho nhãn mã bản client mà trang xem bot vẽ ở mép trên cùng.
const TOP := 24.0

# canvas.gd chứa mọi bảng, view.gd đặt.
var layers
# Nền của hội thoại NPC, view.gd đặt.
var veil:Control
var button := Button.new()
var status := Label.new()
var note := Label.new()
var events := []
var grip:int = Grip.NONE
var styled := -1

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	for label in [status,note]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color",Color.BLACK)
		label.add_theme_constant_override("outline_size",5)
		add_child(label)
	status.add_theme_font_size_override("font_size",22)
	status.add_theme_stylebox_override("normal",box(STATUS,6))
	note.add_theme_font_size_override("font_size",18)
	note.add_theme_color_override("font_color",Color(1.0,0.86,0.45))
	note.add_theme_stylebox_override("normal",box(Color(0,0,0,0.72),6))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size",24)
	button.pressed.connect(press)
	add_child(button)
	hide()

static func box(color:Color,radius:int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(4)
	return style

# Hội thoại NPC có nền mờ phủ cả màn. Nút vẫn thấy qua nền đó nên phải bấm được.
func _input(event:InputEvent):
	if not (event is InputEventScreenTouch or event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		return
	if not event.pressed or not button.is_visible_in_tree() or not button.get_global_rect().has_point(event.position):
		return
	if layers.topmost(layers,event.position)!=veil:
		return
	press()
	get_viewport().set_input_as_handled()

func press():
	# Một lần chạm có thể tới hai lần, bằng sự kiện chạm và sự kiện chuột.
	if events.is_empty() and FACES.has(grip) and FACES[grip][2]:
		events.append({"op":FACES[grip][2]})

func drain() -> Array:
	var result := events
	events = []
	return result

func display(next:int,text:String):
	grip = next
	visible = FACES.has(grip) or not text.is_empty()
	var face:Array = FACES.get(grip,["","",""])
	status.text = RECONNECTING if grip==Grip.ASKING and text else face[0]
	status.visible = not face[0].is_empty()
	button.text = face[1]
	button.visible = not face[1].is_empty()
	note.text = text
	note.visible = not text.is_empty()
	if styled!=grip and COLORS.has(grip):
		styled = grip
		for state in ["normal","hover","pressed"]:
			var style := box(COLORS[grip].lightened(0.12) if state=="hover" else COLORS[grip],8)
			style.border_color = Color.WHITE
			style.set_border_width_all(2)
			button.add_theme_stylebox_override(state,style)

# Dòng trạng thái thay chỗ dòng "Đang xem", nút ở dưới, câu báo dưới cùng.
func arrange(view:Vector2):
	size = Vector2(view.x*0.6,0)
	position = Vector2(view.x*0.2,TOP)
	status.size = Vector2(320,LINE)
	status.position = Vector2((size.x-status.size.x)/2,0)
	button.size = BUTTON
	button.position = Vector2((size.x-BUTTON.x)/2,LINE+6)
	note.size = Vector2(440,34)
	note.position = Vector2((size.x-440)/2,LINE+(BUTTON.y+12 if button.visible else 4.0))

# Những chỗ đang có chữ hoặc nút, để bảng thông báo tránh.
func places() -> Array:
	return [status,button,note].filter(func(part): return part.is_visible_in_tree()).map(func(part): return part.get_global_rect())
