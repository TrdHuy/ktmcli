extends Panel

var title := Label.new()
var level := Label.new()
var bar := ProgressBar.new()
var health := Label.new()
var icon := TextureRect.new()
var element := Label.new()
var role := -1
var check_at := 0
var last_hp := -1
var last_max := -1
var last_level := -1
var last_element := -1

func _ready():
	hide()
	position = Vector2(788,10)
	size = Vector2(286,98)
	mouse_filter = MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("14191ce8")
	background.border_color = Color("bc9d69")
	background.set_border_width_all(2)
	background.set_corner_radius_all(10)
	add_theme_stylebox_override("panel",background)
	for child in [title,level,icon,element,bar,health]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(child)
	title.position = Vector2(70,12)
	title.size = Vector2(202,28)
	title.clip_text = true
	title.add_theme_color_override("font_color",Color("ffdf92"))
	title.add_theme_font_size_override("font_size",19)
	icon.position = Vector2(8,8)
	icon.size = Vector2(54,54)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	element.position = Vector2(4,23)
	element.size = Vector2(62,26)
	element.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.position = Vector2(4,62)
	level.size = Vector2(62,26)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.position = Vector2(70,48)
	bar.size = Vector2(202,30)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("ad3136")
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill",fill)
	health.position = bar.position
	health.size = bar.size
	health.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health.add_theme_constant_override("outline_size",3)

func clear():
	hide()
	last_hp = -1
	last_max = -1
	last_level = -1
	last_element = -1
	role = -1
	icon.texture = null

func display(id:int,monsters:Dictionary,elements:Dictionary,textures:Dictionary,now:int,active:bool,available:bool):
	if not active or id<=0:
		if role!=-1:
			clear()
		return
	if role!=id:
		clear()
		if not monsters.has(id):
			return
		role = id
		check_at = now+200
	if now>=check_at:
		if not monsters.has(id):
			clear()
			return
		check_at = now+200
	visible = available
	if not visible or not monsters.has(id):
		return
	var data:Dictionary = monsters[id]
	var label:String = data[2] if data[2] is String else ""
	if title.text!=label:
		title.text = label
	if last_level!=data[5]:
		last_level = data[5]
		level.text = str(last_level)
	if last_element!=data[4]:
		last_element = data[4]
		var school:Dictionary = elements.get(last_element,{})
		icon.texture = textures.get(school.icons[2]) if school else null
		icon.visible = icon.texture!=null
		element.visible = not icon.visible
		element.text = school.get("name","")
	if last_hp!=data[9] or last_max!=data[10]:
		last_hp = data[9]
		last_max = data[10]
		bar.value = float(last_hp)/last_max if last_max>0 else 0.0
		health.text = "%d/%d"%[last_hp,last_max]
