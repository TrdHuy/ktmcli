extends Control

const INTERVAL := 0.75
const DURATION := 3.0
const START := 340.0                                         # tâm dòng mới, tính từ đáy khung 2230x1080
const LINE := 44.0                                           # khoảng cách hai dòng liền nhau, vừa hơn chiều cao nét chữ kể cả viền
const GAP := 8.0                                             # khoảng hở giữa dòng thấp nhất và dải ở dưới
const COINS := Color("ffff4d")
const POINTS := Color("ff4de4")

var queue := []
var active := []
var pool := preload("element_pool.gd").new(500)
var remaining := 0.0
var avoid := []                                              # chỗ của "Tự tìm đường", "Tự động đánh": chữ chạy ở phía trên
var face:Font                                                # font của bộ Thủy Mặc, null thì font cũ

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	for i in 5:
		pool.register(make_label())

func dress(kit):
	if face or not kit.ready([]):
		return
	face = kit.font(kit.TEXT)
	for label in get_children():
		letters(label)

func letters(label:Label):
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",36)
	label.add_theme_constant_override("outline_size",8)
	label.add_theme_color_override("font_outline_color",Color("14191c"))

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
	if face:
		letters(label)
	label.hide()
	add_child(label)
	return label

func enqueue(notice:Dictionary):
	# Pending notices already reserve a slot, even though their Labels
	# are only needed when playback starts.
	if pool.capacity>=0 and active.size()+queue.size()>=pool.capacity:
		return
	queue.append(notice)

func clear_pending():
	queue.clear()

func clear():
	queue.clear()
	for entry in active:
		pool.release(entry.label,entry.token)
	active.clear()
	remaining = 0.0
	hide()

func play(notice:Dictionary):
	var label:Label = pool.take()
	if not label and pool.can_grow():
		pool.register(make_label())
		label = pool.take()
	if not label:
		return
	label.text = notice.text
	label.add_theme_color_override("font_color",COINS if notice.money else POINTS)
	label.reset_size()
	active.append({"label":label,"age":0.0,"start":START,"token":pool.busy[label]})

func _process(delta:float):
	for i in range(active.size()-1,-1,-1):
		var entry:Dictionary = active[i]
		entry.age += delta
		if entry.age>=DURATION:
			pool.release(entry.label,entry.token)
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
	# Dải hiện ra thì mọi dòng nhường ngay. Dải tắt thì chỉ dòng mới xuống thấp, dòng đang chạy không giật.
	var ground := START
	for area in avoid:
		ground = maxf(ground,(view.y-area.position.y)/factor+active[0].label.size.y/2+GAP)
	for entry in active:
		var label:Label = entry.label
		label.scale = Vector2.ONE*factor
		entry.start = maxf(entry.start,ground)
		var height:float = entry.start+LINE*entry.age/INTERVAL
		label.position = Vector2(view.x*0.5,view.y-height*factor)-label.size*factor*0.5
