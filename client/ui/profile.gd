extends Control

const PK = preload("res://ui/pk_modes.gd")
var points := Button.new()
const RolePart = preload("res://ui/hud/meters.gd")
var portrait_hit := Button.new()
var avatar = preload("res://ui/role_avatar.gd").new()
var mode := Button.new()
var modes := PK.new()
var pk_value := Label.new()
var current_mode := -1
var allocation = preload("res://ui/allocation.gd").new()
var titles = preload("res://ui/titles.gd").new()
var standing = preload("res://ui/standing.gd").new()
var events := []
var gear = preload("res://ui/profile_gear.gd").new()
var panel := Panel.new()
var launch := Button.new()
var face := TextureButton.new()
var tabs = preload("res://ui/role_details.gd").new()
var values:Label = tabs.fields
var picker := preload("res://ui/portrait_picker.gd").new()
var list:GridContainer = picker.list
var swap := Button.new()

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Nhân vật"
	launch.position = Vector2(1190,130)
	launch.size = Vector2(86,45)
	launch.pressed.connect(func(): events.append({"op":"profile"}))
	add_child(portrait_hit)
	portrait_hit.flat = true
	portrait_hit.focus_mode = Control.FOCUS_NONE
	portrait_hit.toggle_mode = true
	portrait_hit.size = RolePart.FACE.size
	portrait_hit.toggled.connect(func(_on:bool): events.append({"op":"profile"}))
	add_child(panel)
	panel.size = Vector2(638,465)
	panel.hide()
	panel.add_child(face)
	face.ignore_texture_size = true
	face.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	face.size = Vector2(100,100)
	face.position = Vector2(26,72)
	face.pressed.connect(picker.open)
	panel.add_child(tabs)
	tabs.position = Vector2(150,65)
	tabs.switch_tab.pressed.connect(switch_tab)
	panel.hidden.connect(tabs.reset)
	panel.hidden.connect(points.show)
	swap.position = Vector2(16,206)
	swap.size = Vector2(122,48)
	swap.text = "Đổi bộ"
	swap.pressed.connect(func(): events.append({"op":"swap_set"}))
	panel.add_child(swap)
	var badge := Button.new()
	badge.position = Vector2(16,274)
	badge.size = Vector2(122,48)
	badge.text = "Danh hiệu"
	badge.pressed.connect(titles.show)
	panel.add_child(badge)
	points.position = Vector2(16,400)
	points.size = Vector2(122,48)
	points.text = "Tiềm năng"
	points.pressed.connect(allocation.open)
	panel.add_child(points)
	pk_value.position = Vector2(150,10)
	pk_value.size = Vector2(330,48)
	pk_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(pk_value)
	add_child(mode)
	mode.size = Vector2(47,47)
	mode.expand_icon = true
	mode.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode.focus_mode = Control.FOCUS_NONE
	mode.pressed.connect(func(): modes.visible = not modes.visible)
	mode.hidden.connect(modes.hide)
	add_child(modes)
	for i in modes.options.size():
		modes.options[i].pressed.connect(choose_mode.bind(PK.OPTIONS.keys()[i]))
	panel.add_child(allocation)
	panel.hidden.connect(allocation.hide)
	panel.add_child(titles)
	var ranks := Button.new()
	ranks.position = Vector2(16,340)
	ranks.size = Vector2(122,48)
	ranks.text = "Danh vọng"
	ranks.pressed.connect(standing.show)
	panel.add_child(ranks)
	panel.add_child(standing)
	panel.hidden.connect(standing.hide)
	panel.hidden.connect(titles.reset)
	add_child(picker)
	for box in [panel,modes]:
		var close := Button.new()
		close.text = "Đóng"
		close.position = Vector2(500,10)
		close.size = Vector2(114,48)
		close.pressed.connect(box.hide)
		box.add_child(close)
	panel.hidden.connect(picker.hide)
	modes.move_to_front()
	allocation.move_to_front()
	titles.move_to_front()
	standing.move_to_front()
	picker.move_to_front()
	panel.add_child(gear)
	panel.hidden.connect(gear.reset)

# Chế độ khán giả: xem trang bị, chỉ số, tiềm năng, danh hiệu, danh vọng; không đổi gì.
func read_only():
	swap.hide()
	face.disabled = true
	mode.disabled = true
	titles.locked = true
	allocation.read_only()
	tabs.locked = true
	tabs.repair.hide()

func update_face(id:int,picture:int,portraits:Dictionary,textures:Dictionary):
	avatar.bind(id,picture,portraits)
	face.texture_normal = avatar.texture(textures)

func update_mode(id:int,value:int,textures:Dictionary={},margin:=0.0):
	portrait_hit.position = RolePart.FACE.position+Vector2(margin,0)
	mode.position = Vector2(margin+151,56.5)
	modes.position = Vector2(margin+217,54)
	modes.skin(textures)
	var selected := id if id>=0 and id<PK.ICONS.size() else 0
	var image:Texture2D = textures.get(PK.ICONS[selected])
	if current_mode!=selected or mode.icon!=image:
		current_mode = selected
		mode.tooltip_text = PK.OPTIONS.get(selected,"Tùy chọn")
		mode.icon = image
		mode.text = "" if image else "PK"
		mode.flat = image!=null
		mode.self_modulate = Color(1,0,0.8311391) if selected==6 else Color.WHITE
	if panel.visible:
		pk_value.text = "Sát khí  %d"%value

func choose_mode(id:int):
	if not modes.visible or not PK.OPTIONS.has(id):
		return
	events.append({"op":"pk_mode","mode":id})
	modes.hide()

func populate(portraits:Dictionary,textures:Dictionary,sex:int):
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for row in portraits.values():
		if row.Sex!=sex:
			continue
		var b := TextureButton.new()
		b.texture_normal = textures.get(row.SpriteName)
		b.custom_minimum_size = picker.CELL
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.pressed.connect(select.bind(int(row.ID)))
		list.add_child(b)

func select(id:int):
	if not picker.visible:
		return
	events.append({"op":"portrait","id":id})
	picker.hide()

func receive(pair:Dictionary):
	if pair.has("allocated"):
		if panel.visible:
			allocation.open()
		return
	if pair[2]:
		panel.show()
	if not panel.visible:
		return
	var stats:Dictionary = pair[1]
	allocation.stats = stats
	tabs.display(stats)

func switch_tab():
	tabs.toggle()
	points.visible = not tabs.extra.visible
	if points.visible:
		events.append({"op":"profile"})

func update_resources(vitals:Dictionary,energy:Array,symbols:Dictionary):
	tabs.refresh(vitals,energy,symbols)
