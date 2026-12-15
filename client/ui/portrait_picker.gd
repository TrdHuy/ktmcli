extends ColorRect

const DESIGN := Vector2(2230,1080)
const CELL := Vector2(180,180)
var frame := Panel.new()
var scroll := ScrollContainer.new()
var list := GridContainer.new()
var close := Button.new()

func _ready():
	hide()
	color = Color(0,0,0,0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	frame.size = Vector2(700,400)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("201e1c")
	frame.add_theme_stylebox_override("panel",surface)
	var title := Label.new()
	title.text = "Chọn biểu tượng nhân vật"
	title.position = Vector2(37.19,32)
	title.size = Vector2(515.62,50)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_color_override("font_color",Color("ffdf92"))
	frame.add_child(title)
	frame.add_child(close)
	close.position = Vector2(600,0)
	close.size = Vector2(100,100)
	close.flat = true
	close.text = "×"
	close.add_theme_font_size_override("font_size",53)
	close.pressed.connect(hide)
	frame.add_child(scroll)
	scroll.position = Vector2(37.19,132)
	scroll.size = Vector2(629.1095,230.9003)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 6
	scroll.add_child(list)
	list.columns = 3
	list.add_theme_constant_override("h_separation",43)
	list.add_theme_constant_override("v_separation",43)
	resized.connect(layout)
	layout()

func layout():
	frame.scale = Vector2.ONE*minf(size.x/DESIGN.x,size.y/DESIGN.y)
	frame.position = (size-frame.size*frame.scale)/2

func open():
	if visible:
		return
	show()
	scroll.scroll_vertical = 0
