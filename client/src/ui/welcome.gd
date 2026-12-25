extends TextureRect

const Markup = preload("res://ui/hud/markup.gd")
var heading := RichTextLabel.new()
var body := RichTextLabel.new()
var accept := TextureButton.new()

func _ready():
	hide()
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	size = Vector2(1448,1027)
	for label in [heading,body]:
		add_child(label)
		label.bbcode_enabled = true
	heading.position = Vector2(681.5,94.65)
	heading.size = Vector2(551.2,77.7)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.scroll_active = false
	heading.add_theme_color_override("default_color",Color(0.04273,0.51887,0))
	heading.add_theme_font_size_override("normal_font_size",60)
	body.position = Vector2(738.55,200.35)
	body.size = Vector2(435.8,649.9)
	body.add_theme_color_override("default_color",Color(0.40566,0,0))
	body.add_theme_font_size_override("normal_font_size",36)
	add_child(accept)
	accept.position = Vector2(1095.5,872)
	accept.size = Vector2(147,71)

func layout(view:Vector2):
	scale = Vector2.ONE*minf(view.x/2230,view.y/1080)
	position = (view-size*scale)/2

func present(data:Dictionary,images:Dictionary):
	texture = images.frame
	accept.texture_normal = images.ok
	heading.text = Markup.colors(data.title)
	body.text = Markup.colors(data.content)
	body.scroll_to_line(0)
	show()

func clear():
	hide()
	texture = null
	accept.texture_normal = null
	body.clear()
	heading.clear()
