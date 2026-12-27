extends ColorRect

# Coordinates are in the original 1080-high UI space. The panel pivots
# around its upper midpoint, as does the icon slot.
const OFFSET := Vector2(0,100)
var icon := TextureRect.new()
var title := Label.new()
var level := Label.new()
var details := RichTextLabel.new()
var close := Button.new()

func _ready():
	hide()
	set_process(false)
	color = Color("10151cf5")
	size = Vector2(500,309)
	for node in [icon,title,level,details,close]:
		add_child(node)
	icon.position = Vector2(18,18)
	icon.size = Vector2(94,94)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.position = Vector2(130,14)
	title.size = Vector2(274,70)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.clip_text = true
	title.add_theme_font_size_override("font_size",22)
	title.add_theme_color_override("font_color",Color("ffdf92"))
	level.position = Vector2(130,86)
	level.add_theme_font_size_override("font_size",26)
	close.text = "×"
	close.add_theme_font_size_override("font_size",42)
	close.size = Vector2(100,100)
	close.position = Vector2(400,0)
	close.pressed.connect(dismiss)
	details.position = Vector2(24,135)
	details.size = Vector2(452,152)
	details.add_theme_font_size_override("normal_font_size",26)
	details.bbcode_enabled = true

const ART := ["chung/khung_toi","chung/nut_dong"]

func dress(kit):
	color = Color.TRANSPARENT
	add_child(kit.panel("chung/khung_toi",Rect2(Vector2.ZERO,size),0.5))
	move_child(get_child(-1),0)
	kit.write(title,kit.TITLE,27,Color("ffdf92"))
	kit.write(level,kit.TEXT,30,kit.CREAM)
	kit.write(details,kit.TEXT,31,kit.CREAM)
	kit.symbol(close,"chung/nut_dong",56)

func dismiss():
	hide()
	print("EFFECT_CLOSED")

func display(effect:Dictionary,anchor:Vector2,texture:Texture2D):
	icon.texture = texture
	var view := get_viewport_rect().size
	scale = Vector2.ONE*minf(view.x/1920.0,view.y/1080.0)
	position = anchor+(OFFSET-Vector2(size.x/2,0))*scale
	title.text = effect.name
	level.text = "Cấp %d"%effect.level
	details.text = preload("markup.gd").colors(effect.attributes)
	set_process(true)
	show()
	print("EFFECT_DETAIL ",effect.id)

func _process(_dt):
	set_process(false)
	details.scroll_to_line(0)
