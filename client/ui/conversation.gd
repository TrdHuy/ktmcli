extends PanelContainer

var textures := {}
var header := Label.new()
var content := VBoxContainer.new()
var scroll := ScrollContainer.new()
var events := []
var current := {}
var selected := -1
var accept := Button.new()

func _ready():
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("171f24f5")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	add_theme_stylebox_override("panel",style)
	var stack := VBoxContainer.new()
	add_child(stack)
	var line := HBoxContainer.new()
	stack.add_child(line)
	header.add_theme_color_override("font_color",Color("ffdf92"))
	header.add_theme_font_size_override("font_size",26)
	header.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(header)
	var close := Button.new()
	close.text = "Đóng"
	close.custom_minimum_size = Vector2(105,52)
	close.pressed.connect(hide)
	line.add_child(close)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(scroll)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(content)
	accept.text = "Đồng ý"
	accept.custom_minimum_size.y = 54
	accept.pressed.connect(confirm)
	stack.add_child(accept)

func layout(view:Vector2):
	size = Vector2(minf(view.x-60,820),minf(view.y-80,510))
	position = ((view-size)*0.5).round()

func display(data:Dictionary):
	events.clear()
	selected = -1
	current = data
	hide()
	if data.get("close",false):
		return
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	header.text = data.title
	var body := Label.new()
	body.text = data.body
	body.add_theme_font_size_override("font_size",22)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.y = 80
	content.add_child(body)
	var group := ButtonGroup.new()
	for i in data.items.size():
		var item:Dictionary = data.items[i]
		var option := Button.new()
		option.text = "%s × %d"%[item.name,item.quantity]
		if not item.icon.is_empty():
			var atlas := AtlasTexture.new()
			atlas.atlas = textures["items%d"%int(item.icon[0])]
			atlas.region = Rect2(item.icon[1],item.icon[2],item.icon[3],item.icon[4])
			option.icon = atlas
			option.expand_icon = true
			option.add_theme_constant_override("icon_max_width",46)
		option.disabled = not data.selectable
		option.custom_minimum_size.y = 54
		option.toggle_mode = true
		option.button_group = group
		option.pressed.connect(pick.bind(item.index))
		content.add_child(option)
	for key in data.choices:
		var choice := Button.new()
		choice.text = data.choices[key]
		choice.custom_minimum_size.y = 58
		choice.add_theme_font_size_override("font_size",22)
		choice.pressed.connect(answer.bind(key))
		content.add_child(choice)
	accept.visible = data.selectable
	accept.disabled = true
	scroll.scroll_vertical = 0
	show()

func answer(key:int):
	events.append({"op":"answer","id":current.id,"npc":current.npc,"choice":key})

func pick(index:int):
	selected = index
	accept.disabled = false

func confirm():
	if selected>=0:
		events.append({"op":"answer","id":current.id,"npc":current.npc,"item":selected})

func drain() -> Array:
	var result := events
	events = []
	return result
