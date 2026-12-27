extends ScrollContainer

const Spans = preload("name_spans.gd")
const GROUPS := {"npc":"NPC","monster":"Bãi train","portal":"Điểm truyền tống"}
var column := VBoxContainer.new()
var section := {}
var selected:Button
var destinations := []
# Khung dựng từ prefab, null khi dùng kiểu cũ. Khi đó danh sách tính theo đơn vị của prefab.
var window
var arrows := {}                        # nhóm → mũi tên ở dòng tiêu đề

func _ready():
	add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true

func reset():
	selected = null
	section.clear()
	arrows.clear()
	destinations.clear()
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	scroll_vertical = 0

# Vẽ các dòng theo mẫu Location Prefabs của UILocalMap.
func dress(frame):
	window = frame
	column.add_theme_constant_override("separation",0)
	vertical_scroll_mode = SCROLL_MODE_SHOW_NEVER

func skin(button:Button,template:String,label:String,plain:StyleBox,active:StyleBox,icon:String) -> TextureRect:
	var text:Dictionary = window.specs[label].text
	var inset:float = window.specs[label].rect[0]
	for state in ["normal","hover","disabled"]:
		button.add_theme_stylebox_override(state,plain)
	for state in ["pressed","hover_pressed"]:
		button.add_theme_stylebox_override(state,active)
	button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	var letters:Font = window.font_of(text.get("style",[]))
	if letters:
		button.add_theme_font_override("font",letters)
	button.add_theme_font_size_override("font_size",window.letter_size(text))
	button.add_theme_color_override("font_outline_color",window.RIM)
	button.add_theme_constant_override("outline_size",roundi(window.letter_size(text)*window.RIM_SIZE))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,window.shade(text.color))
	if window.kit:
		var head:bool = template==window.GROUP
		button.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.add_theme_constant_override("outline_size",0)
		window.kit.write(button,window.kit.TITLE if head else window.kit.TEXT,window.kit.Fit.points(window.kit.font(window.kit.TEXT),button.text,
			Vector2(window.specs[label].rect[2],INF),34,20,false))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			button.add_theme_color_override(state,window.kit.CREAM if head else window.kit.INK)
	for box in [plain,active]:
		box.set_content_margin(SIDE_LEFT,inset)
		box.set_content_margin(SIDE_RIGHT,window.specs[template].rect[2]-inset-window.specs[label].rect[2])
	button.custom_minimum_size.y = window.specs[template].rect[3]
	if "upper" in text.get("style",[]):
		button.text = button.text.to_upper()
	var mark := TextureRect.new()
	mark.texture = window.sprite(icon)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if window.kit else TextureRect.STRETCH_SCALE
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(mark)
	var place:Array = window.specs[template+"/Icon"].rect
	mark.position = Vector2(place[0],place[1])
	mark.size = Vector2(place[2],place[3])
	return mark

func dress_header(button:Button) -> TextureRect:
	var sprite:String = window.specs[window.GROUP+"/Background"].image.sprite
	return skin(button,window.GROUP,window.GROUP+"/Label",window.box(sprite),window.box(sprite),window.ARROWS[0])

func dress_entry(button:Button):
	var sprite:String = window.specs[window.ENTRY+"/Background"].image.sprite
	skin(button,window.ENTRY,window.ENTRY+"/TextMeshPro Text",StyleBoxEmpty.new(),window.box(sprite),
		window.specs[window.ENTRY+"/Icon"].image.sprite)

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
		if window:
			arrows[key] = dress_header(header)
		header.toggled.connect(expand.bind(key))
		column.add_child(header)
		var body := VBoxContainer.new()
		if window:
			body.add_theme_constant_override("separation",5)
		body.hide()
		column.add_child(body)
		section[key] = body
		for row in entries:
			var parts := Spans.read(row[1],Color.TRANSPARENT)
			var button := caption(Spans.plain(row[1]))
			button.tooltip_text = button.text
			button.add_theme_color_override("font_pressed_color",Color("83ff00"))
			if window:
				dress_entry(button)
			# A button has one color. Names from the server are tagged as a whole.
			if parts and parts[0][1]!=Color.TRANSPARENT:
				for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
					button.add_theme_color_override(state,window.kit.shade(parts[0][1]) if window and window.kit else parts[0][1])
			button.toggled.connect(choose.bind(button,Vector2(row[2],row[3])))
			body.add_child(button)

func expand(active:bool,key:String):
	for button in section[key].get_children():
		if selected==button:
			selected = null
		button.set_pressed_no_signal(false)
	section[key].visible = active
	if window:
		arrows[key].texture = window.sprite(window.ARROWS[1 if active else 0])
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
