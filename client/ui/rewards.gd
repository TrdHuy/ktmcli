extends Control

var queue := []
var pending := {}
var next := 0.5
var textures := {}

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func clear():
	for child in get_children():
		child.queue_free()
	queue.clear()
	pending.clear()

func push(item:Dictionary):
	if item.count<=0:
		return
	if pending.has(item.id):
		pending[item.id].count += item.count
	else:
		queue.append(item.id)
		pending[item.id] = item.duplicate()

func take(dt:float) -> Dictionary:
	next -= dt
	if next>0:
		return {}
	next = 0.5
	if queue.is_empty():
		return {}
	var id:int = queue.pop_front()
	var result:Dictionary = pending[id]
	pending.erase(id)
	return result

func _process(dt:float):
	var item := take(dt)
	if item.is_empty():
		return
	var panel := HBoxContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_constant_override("separation",10)
	add_child(panel)
	if not item.icon.is_empty():
		var box:Array = item.icon
		var atlas := AtlasTexture.new()
		atlas.atlas = textures["items%d"%int(box[0])]
		atlas.region = Rect2(box[1],box[2],box[3],box[4])
		var icon := TextureRect.new()
		icon.texture = atlas
		icon.custom_minimum_size = Vector2(48,48)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		panel.add_child(icon)
	for text in [item.name,"SL: %d"%item.count]:
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.text = text
		label.add_theme_font_size_override("font_size",20)
		label.add_theme_constant_override("outline_size",7)
		label.add_theme_color_override("font_color",item.color if text==item.name else Color.WHITE)
		panel.add_child(label)
	panel.size = panel.get_combined_minimum_size()
	panel.pivot_offset = panel.size/2
	var center := (size-panel.size)/2
	panel.position = center
	var animation := panel.create_tween()
	animation.tween_interval(0.5)
	animation.tween_property(panel,"scale",Vector2.ONE*1.5,0.5)
	animation.parallel().tween_property(panel,"position",center+Vector2(0,-100),0.5)
	animation.tween_property(panel,"scale",Vector2.ZERO,1)
	animation.parallel().tween_property(panel,"position",center+Vector2(586,600),1)
	animation.tween_callback(panel.queue_free)
	print("ITEM_HINT amount=",item.count)
