extends Button

# A toggle chooses by selection. A command chooses by interactability.
const STATES := ["normal","hover","pressed","hover_pressed","disabled"]
var normal_key := ""
var alternate_key := ""
var normal_image:Texture2D
var alternate_image:Texture2D
var embedded := true
var background_visible := true
var normal_color:Variant
var active_color:Variant
var looks := []                                             # khung của bộ Thủy Mặc: thường, đang chọn hoặc bị khóa, ô trống
var image_color := Color.WHITE:
	set(value):
		image_color = value
		refresh()

func configure(normal:String,alternate:String,group:ButtonGroup=null,
		caption_in_image:bool=true,independent_toggle:=false):
	normal_key = normal
	alternate_key = alternate
	embedded = caption_in_image
	toggle_mode = group!=null or independent_toggle
	button_group = group
	if toggle_mode and not toggled.is_connected(refresh):
		toggled.connect(refresh)
	refresh()

func bind_images(images:Dictionary):
	var first:Texture2D = images.get(normal_key)
	var second:Texture2D = images.get(alternate_key)
	if normal_image==first and alternate_image==second:
		return
	normal_image = first
	alternate_image = second
	refresh()

func colors(normal:Variant=null,active:Variant=null):
	normal_color = normal
	active_color = active
	refresh()

func wear(frames:Array):
	looks = frames
	refresh()

func show_background(value:bool):
	background_visible = value
	refresh()

func refresh(_selected:bool=false):
	var active := toggle_mode and button_pressed
	var color:Variant = active_color if active else normal_color
	for state in STATES:
		var alternate:bool = active if toggle_mode else state=="disabled"
		var image := alternate_image if alternate else normal_image
		if not background_visible:
			add_theme_stylebox_override(state,StyleBoxEmpty.new())
		elif looks:
			add_theme_stylebox_override(state,looks[2] if state=="disabled" and looks.size()>2 else looks[int(alternate)])
		elif image:
			var style := StyleBoxTexture.new()
			style.texture = image
			style.modulate_color = image_color
			add_theme_stylebox_override(state,style)
		else:
			remove_theme_stylebox_override(state)
		var key:String = "font_color" if state=="normal" else "font_"+state+"_color"
		if embedded and image and background_visible and not looks:
			add_theme_color_override(key,Color.TRANSPARENT)
		elif color is Color:
			add_theme_color_override(key,color)
		else:
			remove_theme_color_override(key)
