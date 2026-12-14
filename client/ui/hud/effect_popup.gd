extends ColorRect

var icon := TextureRect.new()
var title := Label.new()
var details := RichTextLabel.new()
var close := Button.new()

func _ready():
	hide()
	color = Color("10151cf5")
	size = Vector2(470,222)
	for node in [icon,title,details,close]:
		add_child(node)
	icon.position = Vector2(15,14)
	icon.size = Vector2(48,48)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.position = Vector2(76,12)
	title.size = Vector2(320,50)
	title.clip_text = true
	title.add_theme_font_size_override("font_size",20)
	title.add_theme_color_override("font_color",Color("ffdf92"))
	close.text = "×"
	close.add_theme_font_size_override("font_size",30)
	close.size = Vector2(56,54)
	close.position = Vector2(406,8)
	close.pressed.connect(dismiss)
	details.position = Vector2(16,75)
	details.size = Vector2(438,132)
	details.add_theme_font_size_override("normal_font_size",21)
	details.bbcode_enabled = true

func dismiss():
	hide()
	print("EFFECT_CLOSED")

func display(effect:Dictionary,origin:Vector2,sheet:Texture2D):
	var slice := AtlasTexture.new()
	slice.atlas = sheet
	var box:Array = effect.icon
	slice.region = Rect2(box[0],box[1],box[2],box[3])
	icon.texture = slice
	position = (origin+Vector2(0,61)).clamp(Vector2.ZERO,(get_viewport_rect().size-size).max(Vector2.ZERO))
	title.text = "%s\nCấp %d"%[effect.name,effect.level]
	var text:String = effect.attributes.replace("[","[lb]")
	text = text.replace("</color>","[/color]")
	var colors := RegEx.create_from_string("<color=(#[a-fA-F0-9]{6,8})>")
	details.text = colors.sub(text,"[color=$1]",true)
	details.scroll_to_line(0)
	show()
	print("EFFECT_DETAIL ",effect.id)
