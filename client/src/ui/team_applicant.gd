extends Control

const Spans = preload("name_spans.gd")
const COLORS = preload("contact_row.gd").COLORS
var role := -1
var background := TextureRect.new()
var border := TextureRect.new()
var portrait := TextureRect.new()
var title := Label.new()
var level := Label.new()
var faction := Label.new()
var approve := Button.new()
var reject := Button.new()
var kit = null

func _init():
	custom_minimum_size = Vector2(700,200)
	for image in [background,border,portrait]:
		add_child(image)
		image.mouse_filter = MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.size = custom_minimum_size
	border.size = Vector2(129,130)
	portrait.size = border.size-Vector2(6,6)
	for image in [border,portrait]:
		image.position = Vector2(102.1,100)-image.size/2
	field(title,189,34,284)
	field(Label.new(),189,78,80,"Cấp:")
	field(level,270,78,195)
	field(Label.new(),189,123,80,"Phái:")
	field(faction,270,123,203)
	for button in [approve,reject]:
		add_child(button)
		button.size = Vector2(190,65)
		button.position = Vector2(583.9,59.7 if button==approve else 141.9)-button.size/2
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER

func dress(next):
	kit = next
	add_child(kit.panel("chung/dong_ds",Rect2(Vector2.ZERO,custom_minimum_size),0.9))
	move_child(get_child(-1),0)
	add_child(kit.picture("hud/khung_chan_dung",Rect2(18,18,171,166)))
	kit.button(approve,"chung/nut_chinh",30)
	kit.button(reject,"chung/nut_phu",30,kit.INK)

func field(label:Label,x:int,y:int,width:int,caption:String=""):
	add_child(label)
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",30)
	label.add_theme_constant_override("outline_size",3)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(width,40)
	label.position = Vector2(x,y)
	label.text = caption

func display(person:Dictionary,schools:Dictionary,faces:Dictionary,images:Dictionary):
	var school:Dictionary = schools.get(str(person.faction),{})
	var face:Dictionary = faces.get(str(person.portrait),{})
	if not kit:
		background.texture = images.get("team_Background_Avatar")
		border.texture = images.get("team_Avatar")
	portrait.texture = images.get(face.get("SpriteName",""))
	title.text = Spans.plain(person.name)
	level.text = str(person.level)
	faction.text = school.get("Name","")
	faction.add_theme_color_override("font_color",COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	if not kit:
		approve.icon = images.get("team_Btn_dongy")
		reject.icon = images.get("team_Btn_tuchoi")
	for button in [approve,reject]:
		button.flat = button.icon!=null
		button.tooltip_text = "Đồng ý" if button==approve else "Từ chối"
		button.text = "" if button.icon else button.tooltip_text
	if kit:
		for label in get_children().filter(func(node): return node is Label):
			kit.relabel(label,label.text,36)
