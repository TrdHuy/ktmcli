extends Control

const Item = preload("res://ui/item_box.gd")
var grid := preload("res://ui/bag_slots.gd").new(5,62.0)
var inventory_scroll:ScrollContainer
var returns := VBoxContainer.new()
var events := []

func _ready():
	hide()
	position = Vector2(20,70)
	size = Vector2(760,390)
	returns.size_flags_horizontal = SIZE_EXPAND_FILL
	for row in [["Túi đồ",0,350,grid],["Mua lại",363,397,returns]]:
		var title := Label.new()
		title.text = row[0]
		title.position.x = row[1]
		title.add_theme_color_override("font_color",Color("f7d68b"))
		add_child(title)
		var scroll := ScrollContainer.new()
		scroll.position = Vector2(row[1],32)
		scroll.size = Vector2(row[2],356)
		if row[3]==grid:
			inventory_scroll = scroll
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
			scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		else:
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.add_child(row[3])
		add_child(scroll)

func load_items(data:Dictionary,textures:Dictionary,animate:bool):
	if not animate or data.reload:
		grid.clear()
	if not animate:
		inventory_scroll.scroll_horizontal = 0
	for slot in grid.display(data.capacity,data.slots,textures,animate and not data.reload):
		slot.pressed.connect(inspect.bind(slot,true))
	if data.has("buyback"):
		for old in returns.get_children():
			returns.remove_child(old)
			old.queue_free()
		for item in data.buyback:
			add_return(item,textures)

func add_return(item:Dictionary,textures:Dictionary):
	var line := HBoxContainer.new()
	returns.add_child(line)
	var cell := Item.new()
	line.add_child(cell)
	cell.display(item,textures,false)
	cell.pressed.connect(inspect.bind(cell,false))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(column)
	for value in [item.name,item.cost]:
		var label := Label.new()
		label.clip_text = true
		label.text = value
		label.tooltip_text = value
		label.add_theme_color_override("font_color",item.color if column.get_child_count()==0 else Color("ffdf3d"))
		column.add_child(label)
	var button := Button.new()
	button.text = "Mua lại"
	button.custom_minimum_size = Vector2(105,52)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.pressed.connect(recover.bind(item.db))
	line.add_child(button)

func inspect(cell:Item,sell:bool):
	var item:Dictionary = cell.entry
	if visible and item:
		events.append({"op":"inspect_item","row":item.source,"actions":item.actions if sell else []})

func recover(db:int):
	if visible:
		events.append({"op":"shop","action":"recover","id":db})
