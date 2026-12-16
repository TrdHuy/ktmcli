extends ColorRect

# The scene disables this panel. It has no runtime subscription or log sink.
const REGULAR := Vector2(600,300)
const EXPANDED := Vector2(1200,800)
const INSET := Vector2(274.8,81.022644)
const TAGS := {
	"log":["LOG","dedede"],"success":["SUCCESS","7eff2e"],"info":["INFO","70c1ff"],
	# The original labels warnings and errors alike, with different tints.
	"warning":["ERROR","ff1f1f"],"error":["ERROR","ffea70"],"exception":["EXCEPTION","ffb92e"]
}

enum Severity { LOG, SUCCESS, INFO, WARNING, ERROR, EXCEPTION }
const CHANNELS := ["log","success","info","warning","error","exception"]
static var current:WeakRef

# No buffering, console creation or process logging. Closing the panel
# disconnects it immediately, before the queued deletion runs.
static func write_debug(level:int,text:String):
	if not current or level<0 or level>=CHANNELS.size():
		return
	var panel = current.get_ref()
	if panel and not panel.is_queued_for_deletion():
		panel.write(CHANNELS[level],text)

var title := ColorRect.new()
var body := ColorRect.new()
var bar := ColorRect.new()
var scroll := ScrollContainer.new()
var lines := VBoxContainer.new()
var clear := Button.new()
var zoom := Button.new()
var close := Button.new()
var drag := preload("res://ui/panel_drag.gd").new()
var view := Vector2.ZERO
var maximized := false
var capacity := 50

func _init():
	hide()

func _ready():
	current = weakref(self)
	color = Color("00ff10")
	title.color = Color.BLACK
	body.color = Color("262626")
	bar.color = Color("1a1a1a")
	add_child(title)
	add_child(body)
	add_child(bar)
	var heading := Label.new()
	heading.text = "DEBUG CONSOLE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size",30)
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	title.add_child(heading)
	heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.gui_input.connect(handle)
	var x := 0.0
	for row in [[clear,"Xóa",106.40662,"003d3f"],[zoom,"Phóng to",157.04828,"4a0076"],[close,"Đóng khung",196.33008,"800100"]]:
		var button:Button = row[0]
		var style := StyleBoxFlat.new()
		style.bg_color = Color(row[3])
		button.text = row[1]
		button.position = Vector2(x,0)
		button.size = Vector2(row[2],44.438416)
		button.add_theme_font_size_override("font_size",24)
		button.add_theme_stylebox_override("normal",style)
		bar.add_child(button)
		x += row[2]+2.0
	clear.pressed.connect(erase)
	zoom.pressed.connect(toggle)
	close.pressed.connect(destroy)
	add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(lines)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation",10)
	layout(get_viewport_rect().size)

func layout(screen:Vector2):
	view = screen
	scale = Vector2.ONE*minf(view.x/2230,view.y/1080)
	size = EXPANDED if maximized else REGULAR
	position = Vector2(view.x,0)+Vector2(-INSET.x-size.x,INSET.y)*scale
	title.position = Vector2(2,2)
	title.size = Vector2(size.x-4,50)
	body.position = Vector2(2,54)
	body.size = size-Vector2(4,56)
	bar.position = body.position
	bar.size = Vector2(body.size.x,44.438416)
	scroll.position = body.position+Vector2(13.04,49.95)
	scroll.size = body.size-Vector2(23.28,59.49)

func handle(event:InputEvent):
	if not visible:
		return
	var id:int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			drag.begin(id,title.get_global_transform()*event.position)
		else:
			drag.finish(id)
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		position = drag.move(id,title.get_global_transform()*event.position,get_global_rect(),view)

func toggle():
	maximized = not maximized
	zoom.text = "Thu nhỏ" if maximized else "Phóng to"
	layout(view)
	lines.queue_sort()

func erase():
	for line in lines.get_children():
		line.free()

func write(kind:String,text:String):
	if not visible or not TAGS.has(kind) or capacity<=0:
		return
	if lines.get_child_count()>=capacity:
		lines.get_child(0).free()
	var line := RichTextLabel.new()
	line.fit_content = true
	line.scroll_active = false
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("normal_font_size",24)
	line.add_theme_font_size_override("bold_font_size",24)
	line.push_bold()
	line.push_color(Color(TAGS[kind][1]))
	line.add_text("[%s]"%TAGS[kind][0])
	line.pop()
	line.pop()
	line.add_text(" "+text)
	lines.add_child(line)

func destroy():
	current = null
	hide()
	queue_free()
