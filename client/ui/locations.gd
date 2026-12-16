extends ScrollContainer

const GROUPS := {"npc":"NPC","monster":"Bãi train","portal":"Điểm truyền tống"}
var column := VBoxContainer.new()
var section := {}
var selected:Button
var destinations := []

func _ready():
	add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true

func reset():
	selected = null
	section.clear()
	destinations.clear()
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	scroll_vertical = 0

func caption(text:String) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.clip_text = true
	button.custom_minimum_size.y = 42
	button.toggle_mode = true
	button.add_theme_font_size_override("font_size",17)
	return button

func display(data:Dictionary):
	reset()
	for key in GROUPS:
		var entries:Array = data.get(key,[])
		if entries.is_empty():
			continue
		var header := caption(GROUPS[key])
		header.add_theme_color_override("font_color",Color("ffe298"))
		header.toggled.connect(expand.bind(key))
		column.add_child(header)
		var body := VBoxContainer.new()
		body.hide()
		column.add_child(body)
		section[key] = body
		for row in entries:
			var button := caption(row[1])
			button.tooltip_text = row[1]
			button.add_theme_color_override("font_pressed_color",Color("83ff00"))
			button.toggled.connect(choose.bind(button,Vector2(row[2],row[3])))
			body.add_child(button)

func expand(active:bool,key:String):
	for button in section[key].get_children():
		if selected==button:
			selected = null
		button.set_pressed_no_signal(false)
	section[key].visible = active
	print("LOCATION_GROUP ",key," ",active)

func choose(active:bool,button:Button,point:Vector2):
	if not active:
		# The shared toggle group does not allow deselecting its active entry.
		if button==selected:
			button.set_pressed_no_signal(true)
		return
	if selected and selected!=button:
		selected.set_pressed_no_signal(false)
	selected = button
	destinations.append(point)
