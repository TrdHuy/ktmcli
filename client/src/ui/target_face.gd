extends Control

const Fit = preload("fit_text.gd")
const Spans = preload("name_spans.gd")
const NAME := Color("ffdf92")
var raw_title := ""
var points := 24
var title := Label.new()
var level := Label.new()
var bar := ProgressBar.new()
var health := Label.new()
var icon := TextureRect.new()
var border := TextureRect.new()
var strip := TextureRect.new()
var role := -1
var last_hp := 0
var last_max := 0
var last_level := 0
var last_element := -1
var art := {}

func place(node:Control,box:Rect2):
	add_child(node)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.position = box.position
	node.size = box.size
	if node is TextureRect:
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

func caption(node:Label,box:Rect2,points:int):
	place(node,box)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",points)
	node.add_theme_constant_override("outline_size",3)

func setup(player:bool):
	hide()
	points = 26 if player else 24
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(391.84,112.43) if player else Vector2(360.03,100.19)
	place(strip,Rect2(1.71,20.23,300,27.95) if player else Rect2(0,22.53,270,28.54))
	caption(level,Rect2(2,19,43,31) if player else Rect2(0,21,41,31),points)
	caption(title,Rect2(64,19,218,31) if player else Rect2(43,21,213,31),points)
	title.add_theme_color_override("font_color",NAME)
	var bounds := Rect2(1.71,54.2,300,30) if player else Rect2(0,54.38,271.72,27.25)
	place(bar,bounds)
	bar.show_percentage = false
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	bar.max_value = 1.0
	bar.step = 0.0
	caption(health,bounds,26 if player else 20)
	var frame := Rect2(281.74,-6.93,125.33,126.30) if player else Rect2(260,0,100,100)
	place(border,frame)
	place(icon,frame.grow(-4 if player else -3))
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func layout(view:Vector2,margin:=0.0):
	# Leave room for the team button, the last buff row and the radar fold button.
	var right := view.x/2-124
	var width := maxf(size.x,border.get_rect().end.x)
	var available := maxf(1,right-margin-279)
	scale = Vector2.ONE*minf(available/width,minf(view.x/2230.0,view.y/1080.0))
	position = Vector2(right-width*scale.x,123)

const ART := ["hud/khung_muc_tieu","hud/bien_ten","hud/thanh_khung","hud/khung_quai","hud/ruot_mau"]
var kit = null

func dress(next):
	kit = next
	var player := points==26
	border.texture = kit.image("hud/khung_muc_tieu")
	border.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var disc := border.size.x*0.7
	icon.size = Vector2.ONE*disc
	icon.position = border.position+border.size*Vector2(0.498,0.521)-icon.size/2
	add_child(kit.panel("hud/bien_ten",strip.get_rect().grow_individual(8,2,0,2)))
	move_child(get_child(-1),0)
	kit.gauge(bar,"hud/thanh_khung" if player else "hud/khung_quai","hud/ruot_mau")
	points += 3
	for label in [level,title]:
		kit.caption(label,points)
	kit.caption(health,29 if player else 25)

func style(key:String,tint:Color) -> StyleBox:
	if art.has(key):
		var image := StyleBoxTexture.new()
		image.texture = art[key]
		return image
	var fallback := StyleBoxFlat.new()
	fallback.bg_color = tint
	return fallback

func decorate(textures:Dictionary):
	art = textures
	if kit:
		return
	strip.texture = textures.get("Background_name")
	border.texture = textures.get("Avarta_ClassKhac")
	bar.add_theme_stylebox_override("background",style("Background_TheLuc",Color("14191ce8")))
	bar.add_theme_stylebox_override("fill",style("Background_HP",Color("ad3136")))

func vitals(data:Dictionary,hp_key:int):
	var label:String = data[2] if data.get(2) is String else ""
	if raw_title!=label:
		raw_title = label
		var parts := Spans.read(label,NAME)
		Fit.fit(title,"".join(parts.map(func(part): return part[0])),points)
		title.add_theme_color_override("font_color",parts[0][1] if parts else NAME)
	if level.text.is_empty() or last_level!=data[5]:
		last_level = data[5]
		Fit.fit(level,str(last_level),points)
	if health.text.is_empty() or last_hp!=data[hp_key] or last_max!=data[hp_key+1]:
		last_hp = data[hp_key]
		last_max = data[hp_key+1]
		bar.value = float(last_hp)/last_max if last_max>0 else 0.0
		health.text = "%d/%d"%[last_hp,last_max]

func clear():
	hide()
	role = -1
	last_element = -1
	raw_title = ""
	title.text = ""
	level.text = ""
	health.text = ""
	bar.value = 0
	icon.texture = null
