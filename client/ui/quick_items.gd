extends Control

var bar := VBoxContainer.new()
var picker := Panel.new()
var heading := Label.new()
var list := GridContainer.new()
var scroll := ScrollContainer.new()
var close := Button.new()
var events := []
const Hover = preload("res://ui/hover.gd")
var presses := [Hover.new(),Hover.new()]
var selecting := 0
var flashes := [null,null]

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.add_theme_constant_override("separation",9)
	bar.hidden.connect(stop)
	for i in 2:
		var b := Button.new()
		b.custom_minimum_size = Vector2(64,64)
		b.text = "+"
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
		b.button_down.connect(start.bind(i))
		b.button_up.connect(release.bind(i))
		bar.add_child(b)
		var count := Label.new()
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.add_theme_constant_override("outline_size",5)
		b.add_child(count)
		count.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(picker)
	picker.hide()
	picker.size = Vector2(562,395)
	heading.text = "Chọn vật phẩm sử dụng nhanh"
	heading.position = Vector2(22,22)
	picker.add_child(heading)
	close.text = "Đóng"
	close.position = Vector2(417,10)
	close.size = Vector2(122,46)
	close.pressed.connect(picker.hide)
	picker.add_child(close)
	scroll.position = Vector2(22,69)
	scroll.size = Vector2(518,302)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker.add_child(scroll)
	list.columns = 6
	scroll.add_child(list)
	hidden.connect(reset)
	set_process(false)

func layout(view:Vector2):
	size = view
	bar.position = view-Vector2(78,196)
	picker.position = (view-picker.size)/2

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

func fill(button:Button,item:Dictionary,textures:Dictionary):
	button.icon = null
	button.text = "+" if item.id<=0 else item.name
	button.tooltip_text = item.name
	var box:Array = item.icon
	if box and textures.has("items%d"%int(box[0])):
		var atlas := AtlasTexture.new()
		atlas.atlas = textures["items%d"%int(box[0])]
		atlas.region = Rect2(box[1],box[2],box[3],box[4])
		button.text = ""
		button.icon = atlas

func display(data:Dictionary,textures:Dictionary):
	if data.has("entries"):
		for i in 2:
			var item:Dictionary = data.entries[i]
			var button:Button = bar.get_child(i)
			fill(button,item,textures)
			button.get_child(0).text = str(item.count) if item.count>0 else ""
			if item.flash:
				if flashes[i]!=null and flashes[i].is_valid():
					flashes[i].kill()
				button.modulate = Color(2.0,1.8,1.2)
				flashes[i] = button.create_tween()
				flashes[i].tween_property(button,"modulate",Color.WHITE,0.35)
	if data.has("options"):
		selecting = data.slot
		for child in list.get_children():
			child.free()
		for item in data.options:
			var button := Button.new()
			button.custom_minimum_size = Vector2(78,78)
			button.clip_text = true
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			fill(button,item,textures)
			button.pressed.connect(choose.bind(item.id))
			list.add_child(button)
		scroll.scroll_vertical = 0
		picker.show()

func choose(id:int):
	picker.hide()
	events.append({"slot":selecting,"select":id})
