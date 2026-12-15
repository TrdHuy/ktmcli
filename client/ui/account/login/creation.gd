extends Node2D

const SKIN := ["male","male_on","female","female_on","name","create"]
var model := preload("res://ui/account/login/role_intro.gd").new()
var tabs := [TextureButton.new(),TextureButton.new()]
var name_plate := TextureRect.new()
var field := LineEdit.new()
var create := TextureButton.new()
var clips := []
var sheets := []
var male_on := true
var model_index := -1

func _ready():
	hide()
	add_child(model)
	for tab in tabs:
		tab.toggle_mode = true
	for button in tabs+[create]:
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		add_child(button)
	name_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(name_plate)
	field.placeholder_text = "Tên nhân vật"
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	field.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	field.add_theme_font_size_override("font_size",26)
	field.add_theme_constant_override("outline_size",5)
	field.add_theme_color_override("font_outline_color",Color.BLACK)
	field.add_theme_color_override("font_color",Color.WHITE)
	field.add_theme_color_override("font_placeholder_color",Color("cfcfcf"))
	field.add_theme_color_override("caret_color",Color.BLACK)
	add_child(field)
	set_notify_transform(true)
	get_viewport().size_changed.connect(layout)

func display(skins:Dictionary,intros:Array,images:Array,index:int):
	if not skins.has_all(SKIN):
		release()
		return
	clips = intros
	sheets = images
	for i in 2:
		var key := "male" if i==0 else "female"
		tabs[i].texture_normal = skins[key]
		tabs[i].texture_pressed = skins[key+"_on"]
	name_plate.texture = skins.name
	create.texture_normal = skins.create
	show()
	select(index)
	layout()

func press(index:int):
	# The headers have no toggle group in the original prefab. A second tap
	# toggles the male flag without changing the active sprite or preview.
	if model_index==index:
		if index==0:
			male_on = not male_on
		tabs[index].set_pressed_no_signal(true)
		return
	select(index)

func select(index:int):
	model_index = index
	male_on = index==0
	for i in 2:
		tabs[i].button_pressed = i==index
	if index>=0 and index<sheets.size() and index<clips.size() and sheets[index]:
		model.activate(clips[index],sheets[index])
	else:
		model.stop()

func release():
	model_index = -1
	male_on = true
	hide()
	field.release_focus()
	model.stop()
	clips = []
	sheets = []
	name_plate.texture = null
	create.texture_normal = null
	for tab in tabs:
		tab.texture_normal = null
		tab.texture_pressed = null

func layout():
	if not visible:
		return
	var view := get_viewport_rect().size
	var ratio := preload("res://ui/account/login/controls.gd").canvas_ratio(view)
	var center := Vector2(view.x/2,view.y)
	for i in 2:
		tabs[i].size = Vector2(115,96)*ratio
		tabs[i].global_position = Vector2(77.5*ratio,view.y-(312-147*i)*ratio)
	create.size = Vector2(448,128)*ratio
	create.global_position = view-Vector2(475,149)*ratio
	name_plate.size = Vector2(448,98)*ratio
	name_plate.global_position = center-Vector2(224,114)*ratio
	field.size = Vector2(315,49)
	field.scale = Vector2.ONE*ratio
	field.global_position = center-Vector2(181.5,88)*ratio
	model.layout()

func _notification(what:int):
	if what==NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		layout()
