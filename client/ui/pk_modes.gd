extends Panel

# Custom uses the same sprite as Server, but has no selectable row.
const OPTIONS := {0:"Luyện công",1:"Tổ đội",2:"Bang hội",4:"Thiện ác",6:"Server",3:"Đồ sát"}
const ICONS := ["PK_HoaBinh","PK_ToDoi","Pk_Bang","Pk_TatCa","Pk_ThienAc","Pk_Custom","Pk_Custom"]
var options := []
var rules := []
var background:Texture2D

func _ready():
	hide()
	size = Vector2(216,277)
	for i in OPTIONS.size():
		var option := Button.new()
		option.text = OPTIONS[OPTIONS.keys()[i]]
		option.position = Vector2(4,42+39*i)
		option.size = Vector2(208,34)
		option.focus_mode = Control.FOCUS_NONE
		option.add_theme_font_size_override("font_size",17)
		options.append(option)
		add_child(option)
	var title := Label.new()
	title.text = "Trạng thái PK"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("ffdf92"))
	title.add_theme_font_size_override("font_size",18)
	title.position = Vector2(0,10)
	title.size.x = size.x
	add_child(title)
	for i in OPTIONS.size()-1:
		var separator := TextureRect.new()
		separator.position = Vector2(6,77+i*39)
		separator.size = Vector2(204,2)
		separator.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(separator)
		rules.append(separator)

func skin(textures:Dictionary):
	if background==textures.get("Background_bg_thongtin"):
		return
	background = textures.get("Background_bg_thongtin")
	if background:
		var surface := StyleBoxTexture.new()
		surface.texture = background
		for side in 4:
			surface.set_texture_margin(side,7)
		add_theme_stylebox_override("panel",surface)
	else:
		remove_theme_stylebox_override("panel")
	for option in options:
		option.icon = textures.get("Icon_Infor")
		option.flat = background!=null
	for separator in rules:
		separator.texture = textures.get("Line_Infor")
