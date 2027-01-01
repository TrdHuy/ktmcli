extends Control

var bar := HBoxContainer.new()
var picker = preload("select_item.gd").new()
var events := []
const Hover = preload("hover.gd")
var presses := [Hover.new(),Hover.new()]
var selecting := 0
const ItemBox = preload("item_box.gd")

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.add_theme_constant_override("separation",8)
	bar.hidden.connect(stop)
	for i in 2:
		var b := ItemBox.new()
		b.button_down.connect(start.bind(i))
		b.button_up.connect(release.bind(i))
		bar.add_child(b)
		b.custom_minimum_size = Vector2(64,64)
		b.text = "+"
	add_child(picker)
	hidden.connect(reset)
	set_process(false)

const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nut_cong"]
var kit = null
var marks := []                                              # dấu cộng của ô còn trống

func dress(next):
	kit = next
	var rims := Kit.RIMS.map(func(key): return kit.box(key,0.3))
	for box in bar.get_children():
		box.rims = rims
		box.text = ""
		box.add_theme_font_override("font",kit.font(kit.BRIGHT))
		for state in kit.STATES+["disabled"]:
			box.add_theme_stylebox_override(state,rims[0])
		var mark:TextureRect = kit.picture("chung/nut_cong",Rect2(17,17,30,30))
		box.add_child(mark)
		marks.append(mark)

func layout(view:Vector2):
	size = view
	seat(view,0.0,Vector2.ZERO)
	picker.layout(view)

# Hai ô nằm ngang, dưới nút kỹ năng ngoài cùng và bên trái nút đánh.
func seat(view:Vector2,margin:float,shift:Vector2):
	bar.scale = Vector2.ONE*minf(view.x/2230.0,view.y/1080.0)*1.45
	bar.position = view-Vector2(margin,0)-Vector2(698,126)*bar.scale/1.45+shift

func start(index:int):
	presses[index].press()
	set_process(true)

func stop():
	for gesture in presses:
		gesture.cancel()
	set_process(false)

func release(index:int):
	var gesture = presses[index]
	if not gesture.down and not gesture.hovering:
		return
	if gesture.release() & Hover.CLICK:
		events.append({"slot":index+1,"hold":false})
	set_process(presses[0].down or presses[1].down)

func _process(delta:float):
	for i in presses.size():
		if presses[i].advance(delta) & Hover.HOVER:
			events.append({"slot":i+1,"hold":true})
	set_process(presses[0].down or presses[1].down)

func reset():
	stop()
	events.clear()
	picker.hide()

func drain() -> Array:
	var batch := events
	events = []
	return batch

func display(data:Dictionary,textures:Dictionary):
	if data.has("entries"):
		for i in 2:
			var item:Dictionary = data.entries[i]
			var button = bar.get_child(i)
			button.display(item,textures,item.flash)
			button.tooltip_text = item.name
			# An empty slot shows the pattern of its frame, as in the reference.
			if kit:
				marks[i].visible = item.id<=0
			elif item.id<=0 and not button.frames:
				button.text = "+"
	if data.has("options"):
		selecting = data.slot
		picker.open("Chọn vật phẩm sử dụng nhanh",data.options,textures)
		for i in data.options.size():
			var item:Dictionary = data.options[i]
			picker.list.get_child(i).pressed.connect(choose.bind(item.id,item.binding))

func choose(id:int,binding:int):
	picker.hide()
	events.append({"slot":selecting,"select":id,"binding":binding})
