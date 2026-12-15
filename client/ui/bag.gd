extends PanelContainer

var balances := []
var events := []
var title := Label.new()
var grid := GridContainer.new()
var scroll := ScrollContainer.new()
var selected := Label.new()

func _ready():
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("151c21f8")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color",Color("f7d68b"))
	title.add_theme_font_size_override("font_size",24)
	top.add_child(title)
	var sell := Button.new()
	sell.text = "Bày bán"
	sell.custom_minimum_size = Vector2(110,52)
	sell.pressed.connect(func():events.append({"op":"stall","action":1}))
	top.add_child(sell)
	var sort_button := Button.new()
	sort_button.text = "Sắp xếp"
	sort_button.custom_minimum_size = Vector2(110,52)
	sort_button.pressed.connect(func(): events.append({"op":"sort_bag"}))
	top.add_child(sort_button)
	var close := preload("res://ui/bag_close.gd").new()
	close.custom_minimum_size = Vector2(110,52)
	close.pressed.connect(hide)
	top.add_child(close)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	grid.columns = 6
	scroll.add_child(grid)
	selected.custom_minimum_size.y = 46
	selected.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(selected)
	var funds := GridContainer.new()
	funds.columns = 2
	column.add_child(funds)
	for i in 4:
		var value := Label.new()
		value.clip_text = true
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		value.add_theme_font_size_override("font_size",15)
		funds.add_child(value)
		balances.append(value)

func layout(view:Vector2):
	size = Vector2(minf(view.x-44,558),minf(view.y-60,566))
	position = ((view-size)*0.5).round()

func display(data:Dictionary,textures:Dictionary):
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	selected.text = ""
	title.text = "Túi đồ   %d/%d"%[data.used,data.capacity]
	var vacant := StyleBoxFlat.new()
	vacant.bg_color = Color("10171c")
	vacant.border_color = Color("4e4840")
	vacant.set_border_width_all(1)
	vacant.set_corner_radius_all(4)
	for i in data.capacity:
		var button := Button.new()
		button.custom_minimum_size = Vector2(80,80)
		button.disabled = not data.slots.has(i)
		grid.add_child(button)
		if button.disabled:
			button.add_theme_stylebox_override("disabled",vacant)
			continue
		var item:Dictionary = data.slots[i]
		var box:Array = item.icon
		if not box.is_empty():
			var atlas := AtlasTexture.new()
			atlas.atlas = textures["items%d"%int(box[0])]
			atlas.region = Rect2(box[1],box[2],box[3],box[4])
			button.icon = atlas
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			button.text = item.name
			button.clip_text = true
		var count := Label.new()
		count.text = str(item.count)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.add_theme_constant_override("outline_size",6)
		count.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		button.add_child(count)
		button.pressed.connect(show_item.bind(item))
	scroll.scroll_vertical = 0
	show()
	print("BAG_OPEN slots=",data.capacity," visible=",data.slots.size())

func show_item(item:Dictionary):
	if item.has("source"):
		events.append({"op":"inspect_item","row":item.source})
	selected.add_theme_color_override("font_color",item.color)
	selected.text = "%s × %d"%[item.name,item.count]
	print("BAG_SELECTED")

func wallet(labels:Array):
	for i in balances.size():
		if balances[i].text!=labels[i]:
			balances[i].text = labels[i]
			balances[i].tooltip_text = labels[i]
