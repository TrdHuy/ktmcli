extends Control

const INTERVAL := 0.75
const DURATION := 3.0
const COINS := Color("ffff4d")
const POINTS := Color("ff4de4")

var queue := []
var active := []
var pool := []
var remaining := 0.0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	for i in 5:
		pool.append(make_label())

func make_label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bold := FontVariation.new()
	bold.base_font = get_theme_default_font()
	bold.variation_embolden = 0.6
	label.add_theme_font_override("font",bold)
	label.add_theme_font_size_override("font_size",30)
	label.add_theme_constant_override("outline_size",3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.hide()
	add_child(label)
	return label

func enqueue(notice:Dictionary):
	queue.append(notice)

func clear_pending():
	queue.clear()

func clear():
	queue.clear()
	for entry in active:
		entry.label.hide()
		pool.append(entry.label)
	active.clear()
	remaining = 0.0
	hide()

func play(notice:Dictionary):
	var label:Label = pool.pop_back() if pool else make_label()
	label.text = notice.text
	label.add_theme_color_override("font_color",COINS if notice.money else POINTS)
	label.reset_size()
	label.show()
	active.append({"label":label,"age":0.0})

func _process(delta:float):
	for i in range(active.size()-1,-1,-1):
		var entry:Dictionary = active[i]
		entry.age += delta
		if entry.age>=DURATION:
			entry.label.hide()
			pool.append(entry.label)
			active.remove_at(i)
	# One coroutine wake per frame, even after a stall or an empty interval.
	remaining -= delta
	if remaining<=0:
		remaining = INTERVAL
		if queue:
			play(queue.pop_front())
	visible = not active.is_empty()
	if not visible:
		return
	var view := get_viewport_rect().size
	var factor := minf(view.x/2230,view.y/1080)
	for entry in active:
		var label:Label = entry.label
		label.scale = Vector2.ONE*factor
		var height:float = 340+100*entry.age/DURATION
		label.position = Vector2(view.x*0.5,view.y-height*factor)-label.size*factor*0.5
