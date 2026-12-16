extends Range

# Keep the displayed value until the caller accepts the separate number prompt.
var button := Button.new()
var dialog = preload("res://ui/message_box.gd").new()

func _ready():
	step = 1
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	# The field may be below a clipped or scaled container. The modal covers
	# the viewport and must not forward its touch to any purchase controls.
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	overlay.add_child(dialog)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("24221d")
	surface.border_color = Color("aa8850")
	surface.set_border_width_all(2)
	surface.set_corner_radius_all(7)
	dialog.panel.add_theme_stylebox_override("panel",surface)
	dialog.cancel.pressed.connect(close)
	get_viewport().size_changed.connect(layout)
	hidden.connect(close)
	value_changed.connect(func(_value): refresh())
	refresh()

func refresh():
	button.text = str(int(value))

func layout():
	dialog.layout(get_viewport_rect().size)

func ask(label:String,minimum:int,maximum:int,initial:int):
	if dialog.visible or not is_visible_in_tree():
		return
	layout()
	dialog.present({1:0,2:1,3:"",4:label,5:[str(minimum),str(maximum),str(initial)]},true)

func take() -> String:
	if dialog.events.is_empty():
		return ""
	var reply:Dictionary = dialog.events.pop_front()
	return reply.value if reply.accepted else ""

func close():
	dialog.dismiss()
	dialog.events.clear()
