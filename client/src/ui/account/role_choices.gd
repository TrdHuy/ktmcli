extends Control

const Art = preload("controls.gd")
const Ink = preload("ink.gd")
const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}

var ink:Theme
var styled := false
var picked:Texture2D
var intros := []
var sheets := []
var model := preload("role_intro.gd").new()
var slots := []
var selected := -1
var count := 0

func _ready():
	custom_minimum_size = Vector2(314,48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(model)
	set_notify_transform(true)
	visibility_changed.connect(release_hidden)
	get_viewport().size_changed.connect(layout)
	for i in 4:
		var button := Button.new()
		button.size = custom_minimum_size
		add_child(button)
		button.draw.connect(mark.bind(button))
		var fields := []
		for key in ["Tên:","Cấp:","Phái:"]:
			var field := caption(button,70,70)
			field.text = key
			field.position.y = 40*fields.size()
			field.size.y = 31
			field.add_theme_color_override("font_color",Color("fffd00"))
			field.add_theme_font_size_override("font_size",24)
			field.hide()
			fields.append(field)
		slots.append({"button":button,"fields":fields,"title":caption(button,12,142),
			"level":caption(button,156,40),"school":caption(button,198,108)})

func caption(button:Button,x:int,width:int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position.x = x
	label.size = Vector2(width,48)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Art.outline(label)
	button.add_child(label)
	return label

# Khung "đang chọn" chỉ có viền vàng, giữa trong suốt. Vẽ nó đè lên tấm nền xanh, để chữ không nằm trên trời mây.
func mark(button:Button):
	if ink:
		for slot in slots:
			if slot.button==button and slot.assigned:
				var face := Ink.image(ink,"gioi_nu" if slot.sex==1 else "gioi_nam")
				button.draw_texture_rect(face,Rect2(Vector2(74,60)-Vector2(44,45),Vector2(88,90)),false)
	elif picked and button.button_pressed:
		button.draw_texture_rect(picked,Rect2(Vector2.ZERO,button.size),false)

func dress(theme:Theme):
	ink = theme
	for slot in slots:
		slot.button.theme = theme
		slot.button.add_theme_font_size_override("font_size",27)
		for label in [slot.title,slot.level,slot.school]:
			label.add_theme_font_size_override("font_size",28 if label==slot.title else 26)

# Thẻ đang chọn là giấy sáng nên chữ mực, thẻ khác nền mực nên chữ sáng.
func paint(slot:Dictionary):
	var key:String = "the_nv" if slot.assigned else "the_nv_moi"
	if key=="the_nv_moi":
		Ink.box(ink,key).content_margin_left = 136
	Ink.button(slot.button,ink,key,Ink.cream(ink))
	for state in ["pressed","hover_pressed"]:
		slot.button.add_theme_stylebox_override(state,Ink.box(ink,"the_nv_chon"))
	if not slot.assigned:
		return
	var chosen:bool = slot.button.button_pressed
	for label in [slot.title,slot.level]:
		label.add_theme_color_override("font_color",Ink.ink(ink) if chosen else Ink.cream(ink))
	slot.school.add_theme_color_override("font_color",Ink.ink(ink) if chosen else slot.tint)
	for label in [slot.title,slot.level,slot.school]:
		label.add_theme_constant_override("outline_size",0)

func skin(skins:Dictionary):
	if ink:
		styled = skins.has_all(["slot","picked"])
		for i in slots.size():
			for j in 3:
				var label:Label = [slots[i].title,slots[i].level,slots[i].school][j]
				label.position = Vector2(146,4+34*j)
				label.size = Vector2(202,42)
		return
	if not styled and skins.is_empty():
		return
	styled = skins.has_all(["slot","picked"])
	picked = skins.picked if styled else null
	for slot in slots:
		var button:Button = slot.button
		for style in ["normal","hover","pressed","hover_pressed","focus"]:
			if not styled:
				button.remove_theme_stylebox_override(style)
			elif style=="focus":
				button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
			else:
				var image := StyleBoxTexture.new()
				image.texture = skins.slot
				button.add_theme_stylebox_override(style,image)
		if styled:
			button.add_theme_font_size_override("font_size",30)
			slot.title.add_theme_color_override("font_color",Color("9aff00"))
		else:
			button.remove_theme_font_size_override("font_size")
			slot.title.remove_theme_color_override("font_color")
		for i in 3:
			var label:Label = [slot.title,slot.level,slot.school][i]
			if styled:
				label.position = Vector2(140,40*i)
				label.size = Vector2(204,31)
				label.add_theme_font_size_override("font_size",24)
			else:
				label.remove_theme_font_size_override("font_size")
				label.position = Vector2([12,156,198][i],0)
				label.size = Vector2([142,40,108][i],48)

func display(choices:Array,factions:Dictionary):
	count = mini(choices.size(),slots.size())
	selected = -1
	for i in slots.size():
		var slot:Dictionary = slots[i]
		slot.assigned = i<count and choices[i].get("assigned",true)
		slot.button.button_pressed = false
		slot.button.toggle_mode = i<count
		slot.button.text = "" if slot.assigned else ("NHÂN VẬT MỚI" if styled else "Tạo mới")
		for field in slot.fields:
			field.visible = styled and slot.assigned and not ink
		for label in [slot.title,slot.level,slot.school]:
			label.visible = slot.assigned
		if i<count:
			var row:Dictionary = choices[i]
			var school:Dictionary = factions.get(str(row.get("faction",0)),{})
			slot.sex = int(row.get("sex",-1))
			slot.title.text = row.name
			slot.level.text = ("Cấp %d" if ink else "%d")%row.level
			slot.school.text = school.get("Name","")
			slot.tint = COLORS.get(int(school.get("Elemental",0)),Color.WHITE)
			slot.school.add_theme_color_override("font_color",slot.tint)
		if ink:
			paint(slot)
	if not select(0):
		model.stop()
		layout()

func select(index:int) -> bool:
	if index<0 or index>=count:
		return false
	selected = index
	for i in count:
		slots[i].button.button_pressed = i==index
		if ink:
			paint(slots[i])
	var sex:int = slots[index].sex
	if sex in [0,1] and sex<intros.size() and sex<sheets.size() and sheets[sex]:
		model.activate(intros[sex],sheets[sex])
	else:
		model.stop()
	layout()
	return true

func release_hidden():
	if not is_visible_in_tree():
		model.stop()
		intros = []
		sheets = []

func layout():
	# The form remains anchored at bottom center. Place the buttons at the
	# left of the animated model, retaining the compact layout for old packs.
	var view := get_viewport_rect().size
	var ratio := Art.canvas_ratio(view)
	for i in slots.size():
		var button:Button = slots[i].button
		if model.visible or styled:
			# Each slot spans 360 x 120 at reference resolution. Its center
			# is 182 px from the left and measured from the panel top.
			var width := 360.0 if styled else custom_minimum_size.x
			button.scale = Vector2.ONE*(360*ratio/width)
			button.size = Vector2(width,width/3)
			var center:float = view.y/2+([134,264,398,525][i]-317.75)*ratio
			button.global_position = Vector2(2*ratio,center-60*ratio)
		else:
			button.scale = Vector2.ONE
			button.size = custom_minimum_size
			button.position = Vector2(0,(i-3)*64)
		if not styled:
			for label in [slots[i].title,slots[i].level,slots[i].school]:
				label.size.y = button.size.y
	model.layout()

func _notification(what:int):
	if what==NOTIFICATION_TRANSFORM_CHANGED and is_node_ready() and (model.visible or styled):
		layout()
