extends CanvasLayer

var dialog := preload("res://ui/message_box.gd").new()

func _ready():
	# Keep the full viewport covered even from a clipped or scaled panel.
	layer = 2
	add_child(dialog)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("24221d")
	surface.border_color = Color("aa8850")
	surface.set_border_width_all(2)
	surface.set_corner_radius_all(7)
	dialog.panel.add_theme_stylebox_override("panel",surface)
	dialog.cancel.pressed.connect(close)
	get_viewport().size_changed.connect(layout)

func layout():
	dialog.layout(get_viewport().get_visible_rect().size)

func ask(label:String,minimum:int,maximum:int,initial:int):
	if dialog.visible:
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
