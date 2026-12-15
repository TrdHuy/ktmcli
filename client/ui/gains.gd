extends Label

var queue := []
var elapsed := 0.0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_constant_override("outline_size",5)
	add_theme_color_override("font_color",Color("ffe093"))
	size = Vector2(540,45)
	hide()

func clear():
	queue.clear()
	hide()

func _process(delta:float):
	if visible:
		elapsed += delta
		if elapsed>=1.5:
			hide()
	if not visible and queue:
		text = queue.pop_front()
		show()
		elapsed = 0
	if visible:
		var view := get_viewport_rect().size
		position = Vector2((view.x-size.x)/2,view.y-152-14*elapsed)
		modulate.a = minf(1,(1.5-elapsed)*3)
