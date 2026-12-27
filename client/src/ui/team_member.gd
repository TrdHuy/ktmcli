extends "sprite_button.gd"

const Spans = preload("name_spans.gd")
const COLORS = preload("contact_row.gd").COLORS

class Standing extends "role_preview.gd":
	func preview_area() -> Rect2:
		return Rect2(0,0,280,355)

var role := -1
var preview := Standing.new()
var captain := TextureRect.new()
var plus := TextureRect.new()
var faction := Label.new()
var area := Label.new()
var title := Label.new()
var level := Label.new()
var labels := []
var kit = null

func _init():
	custom_minimum_size = Vector2(280,564)
	configure("team_Input_Class","team_Input_Class_Active",null,false,true)
	add_child(preview)
	preview.visibility_changed.connect(preview.restart_idle)
	preview.position = Vector2(0,92)
	preview.size = Vector2(280,355)
	preview.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	for image in [captain,plus]:
		add_child(image)
		image.mouse_filter = MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	captain.size = Vector2(39,52)
	plus.position = Vector2(68,210)
	plus.size = Vector2(144,144)
	for y in [447,503]:
		var strip := TextureRect.new()
		strip.position = Vector2(15,y)
		strip.size = Vector2(250,50)
		strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(strip)
		labels.append(strip)
	for pair in [[faction,9,50,31],[area,60,32,24],[title,447,50,29],[level,503,50,29]]:
		var label:Label = pair[0]
		add_child(label)
		label.position = Vector2(15,pair[1])
		label.size = Vector2(250,pair[2])
		label.clip_text = true
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",pair[3])
		label.add_theme_constant_override("outline_size",3)
	clear()

func dress(next):
	kit = next
	wear([kit.box("xa-hoi/the_thanh_vien"),kit.box("xa-hoi/the_thanh_vien_chon"),kit.box("xa-hoi/the_trong")])
	captain.texture = kit.image("hud/vuong_mien")
	captain.position = Vector2(108,98)
	captain.size = Vector2(64,38)
	for pair in [[faction,22],[area,62],[title,432],[level,480]]:      # bốn dòng chữ nằm gọn trong viền của thẻ
		pair[0].position.y = pair[1]
	plus.modulate.a = 0                                      # hình thẻ trống đã có dấu cộng
	if disabled:
		text = ""

func decorate(images:Dictionary):
	captain.texture = images.get("team_Icon_Doitruong")
	plus.texture = images.get("team_Icon_Plus")
	for strip in labels:
		strip.texture = images.get("team_Input_Name_Level")
	bind_images(images)
	if disabled:
		text = "" if plus.texture else "+"

func clear():
	role = -1
	disabled = true
	button_pressed = false
	for layer in [captain,faction,area,title,level,preview]+labels:
		layer.hide()
	text = "" if plus.texture else "+"
	plus.show()
	preview.release_model()
	if kit:
		text = ""

func display(id:int,person:Dictionary,is_leader:bool,school:Dictionary,map_name:String,look:Dictionary):
	preview.update_model(id,look)
	role = id
	disabled = false
	text = ""
	plus.hide()
	for layer in [faction,area,title,level,preview]+labels:
		layer.show()
	captain.visible = is_leader
	title.text = ("★ " if is_leader and not captain.texture else "")+Spans.plain(person.name)
	level.text = "Cấp: %d"%person.level
	faction.text = school.get("Name","")
	faction.add_theme_color_override("font_color",COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	area.text = map_name
	if kit:
		for pair in [[faction,38],[area,28]]:
			kit.relabel(pair[0],pair[0].text,pair[1])
		for label in [title,level]:                           # hai dòng cuối nằm trên dải núi mực của thẻ
			kit.relabel(label,label.text,34)
			label.add_theme_color_override("font_color",kit.CREAM)
			label.add_theme_color_override("font_outline_color",kit.INK)
			label.add_theme_constant_override("outline_size",8)
