extends Control

var bar := VBoxContainer.new()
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
	bar.add_theme_constant_override("separation",9)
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

func layout(view:Vector2):
	size = view
	bar.position = view-Vector2(78,196)
	picker.layout(view)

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
			if item.id<=0 and not button.frames:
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
