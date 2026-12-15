extends PanelContainer

var textures := {}
var header := Label.new()
var content := VBoxContainer.new()
var scroll := ScrollContainer.new()
var events := []
var current := {}
var selected := -1
var accept := Button.new()
var stack := VBoxContainer.new()
var info := VBoxContainer.new()
var icon := TextureRect.new()
var details := Label.new()
var select := Button.new()
var detail_button := Button.new()
var reward := {}
var inspecting := -1
var options := {}

func _ready():
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("171f24f5")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	add_theme_stylebox_override("panel",style)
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
	add_child(info)
	info.hide()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation",16)
	icon.custom_minimum_size.y = 88
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	info.add_child(icon)
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_font_size_override("font_size",22)
	info.add_child(details)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",18)
	info.add_child(actions)
	var back := Button.new()
	back.text = "Đóng"
	back.pressed.connect(dismiss)
	select.text = "Chọn"
	select.pressed.connect(func():pick(inspecting))
	detail_button.text = "Chi tiết"
	detail_button.pressed.connect(func():events.append({"op":"inspect_item","row":reward}))
	for button in [back,select,detail_button]:
		button.custom_minimum_size = Vector2(160,54)
		actions.add_child(button)

func layout(view:Vector2):
	size = Vector2(minf(view.x-60,820),minf(view.y-80,510))
	position = ((view-size)*0.5).round()

func display(data:Dictionary):
	dismiss()
	options.clear()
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
	if data.items:
		var title := Label.new()
		title.text = "Chọn một vật phẩm trong danh sách sau:" if data.selectable else "Danh sách vật phẩm:"
		content.add_child(title)
	for i in data.items.size():
		var item:Dictionary = data.items[i]
		var option := Button.new()
		option.text = "%s × %d"%[item.name,item.quantity]
		if not item.icon.is_empty() and textures.has("items%d"%int(item.icon[0])):
			var atlas := AtlasTexture.new()
			atlas.atlas = textures["items%d"%int(item.icon[0])]
			atlas.region = Rect2(item.icon[1],item.icon[2],item.icon[3],item.icon[4])
			option.icon = atlas
			option.expand_icon = true
			option.add_theme_constant_override("icon_max_width",46)
		option.custom_minimum_size.y = 54
		options[item.index] = option
		option.pressed.connect(inspect_reward.bind(item))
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

func inspect_reward(item:Dictionary):
	inspecting = item.index
	reward = item.get("source",{})
	detail_button.visible = not reward.is_empty()
	if inspecting==selected:
		options[inspecting].button_pressed = true
	icon.texture = options[inspecting].icon
	icon.visible = icon.texture!=null
	details.text = "%s × %d\n%s"%[item.name,item.quantity,"Khóa" if item.bound else "Không khóa"]
	select.visible = current.selectable
	stack.hide()
	info.show()

func dismiss():
	inspecting = -1
	icon.texture = null
	info.hide()
	stack.show()

func response(key:String,value:int):
	var intent := {"op":"answer","id":current.id,"npc":current.npc}
	if current.has("item_id"):
		intent.item_id = current.item_id
		intent.db_id = current.db_id
	intent[key] = value
	events.append(intent)

func answer(key:int):
	if not visible or info.visible or not current.choices.has(key):
		return
	response("choice",key)

func pick(index:int):
	if not visible or not current.selectable or not options.has(index):
		return
	if selected>=0:
		options[selected].button_pressed = false
		options[selected].toggle_mode = false
	selected = index
	options[index].toggle_mode = true
	options[index].button_pressed = true
	dismiss()
	accept.disabled = false

func confirm():
	if visible and not info.visible and selected>=0:
		response("item",selected)

func drain() -> Array:
	var result := events
	events = []
	return result
