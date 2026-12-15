extends ColorRect

var welcome = preload("res://ui/welcome.gd").new()
var frame = preload("res://ui/dialog_frame.gd").new()
var panel := Panel.new()
var title := Label.new()
var content := RichTextLabel.new()
var accept := Button.new()
var cancel := Button.new()
var events := []
var current := {}

func _ready():
	hide()
	color = Color("101823c9")
	add_child(panel)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("201e1c")
	panel.add_theme_stylebox_override("panel",surface)
	add_child(frame)
	frame.accept.pressed.connect(reply.bind(true))
	frame.cancel.pressed.connect(reply.bind(false))
	add_child(welcome)
	welcome.accept.pressed.connect(reply.bind(true))
	panel.add_child(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_color_override("font_color",Color("ffda87"))
	title.clip_text = true
	panel.add_child(content)
	content.add_theme_font_size_override("normal_font_size",19)
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(accept)
	panel.add_child(cancel)
	accept.text = "Đồng ý"
	cancel.text = "Hủy bỏ"
	for button in [accept,cancel]:
		button.size = Vector2(198,54)
	accept.pressed.connect(reply.bind(true))
	cancel.pressed.connect(reply.bind(false))

func layout(view:Vector2):
	size = view
	welcome.layout(view)
	frame.layout(view)
	panel.position = (view-panel.size)/2

func present(data:Dictionary,images:Dictionary={}):
	if data.is_empty():
		dismiss()
		return
	current = data
	frame.clear()
	if not data.welcome and frame.texture:
		panel.hide()
		welcome.clear()
		color = Color(0,0,0,1.0/3)
		frame.present(data)
		show()
		return
	if data.welcome and images.get("frame") and images.get("ok"):
		panel.hide()
		color = Color(0,0,0,0.27451)
		welcome.present(data,images)
		show()
		return
	welcome.clear()
	color = Color("101823c9")
	panel.show()
	title.text = data.title
	content.text = data.content
	panel.size = Vector2(780,540) if data.welcome else Vector2(560,306)
	panel.position = (size-panel.size)/2
	title.position = Vector2(16,12)
	title.size = Vector2(panel.size.x-32,44)
	accept.visible = data.ok!=null
	cancel.visible = data.cancel!=null
	var pair := accept.visible and cancel.visible
	var center := panel.size.x/2
	var y := panel.size.y-75
	accept.position = Vector2(center-(212 if pair else 99),y)
	cancel.position = Vector2(center+(14 if pair else -99),y)
	content.position = Vector2(26,70)
	content.size = Vector2(panel.size.x-52,panel.size.y-(165 if accept.visible or cancel.visible else 96))
	content.scroll_to_line(0)
	show()

func reply(confirmed:bool):
	if not visible or current.is_empty():
		return
	var action = current.ok if confirmed else current.cancel
	if action==null:
		return
	if not action.is_empty():
		events.append(action.duplicate(true))
	dismiss()

func dismiss():
	hide()
	welcome.clear()
	frame.clear()
	current = {}
	title.text = ""
	content.text = ""
