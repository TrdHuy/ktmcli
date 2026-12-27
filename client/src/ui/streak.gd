extends Control

const DIGIT_SIZE := [Vector2(95,140),Vector2(65,148),Vector2(93,139),Vector2(97,146),Vector2(96,155),
	Vector2(94,149),Vector2(99,138),Vector2(95,149),Vector2(97,148),Vector2(96,161)]
var background := TextureRect.new()
var fallback := Label.new()
var digits := []
var text := ""
var age := 6.0
var sheet:Texture2D

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(530,251)
	add_child(background)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.size = size
	add_child(fallback)
	fallback.mouse_filter = MOUSE_FILTER_IGNORE
	fallback.position = Vector2(0,50)
	fallback.add_theme_color_override("font_color",Color("ffca52"))
	fallback.add_theme_font_size_override("font_size",52)
	fallback.add_theme_constant_override("outline_size",6)
	hide()

func region(rect:Rect2) -> AtlasTexture:
	if not sheet:
		return null
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = rect
	return tile

const ART := ["hud/bang_muc","hud/dau_lau"]
var kit = null

# Bộ Thủy Mặc không có chữ số vẽ sẵn, nên số viết bằng font tiêu đề. Nền, đầu lâu và chữ mờ dần cùng nhau như hình cũ.
func dress(next):
	kit = next
	background.texture = null
	background.add_child(kit.picture("hud/bang_muc",Rect2(0,20,530,174),TextureRect.STRETCH_SCALE))
	background.add_child(kit.picture("hud/dau_lau",Rect2(34,62,112,88)))
	var words := Label.new()
	words.text = "Liên trảm"
	background.add_child(kit.place(words,Rect2(150,66,170,80)))
	kit.caption(words,46,kit.CREAM,kit.TITLE)
	fallback.text = ""                                       # chữ cũ dài hơn ô mới, để lại thì ô bị nới ra
	kit.place(fallback,Rect2(318,32,190,116))
	fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kit.caption(fallback,104,Color("ffca52"),kit.TITLE)
	render_digits()

func art(texture:Texture2D):
	if kit:
		return
	sheet = texture
	background.texture = region(Rect2(436,0,511,242))
	render_digits()

func render_digits():
	if kit:
		fallback.show()
		fallback.text = text
		fallback.add_theme_font_size_override("font_size",kit.Fit.points(kit.font(kit.TITLE),text,Vector2(190,INF),104,40,false))
		return
	fallback.visible = not sheet
	fallback.text = "Liên trảm "+text
	for i in text.length():
		if digits.size()<=i:
			var digit := TextureRect.new()
			digit.mouse_filter = MOUSE_FILTER_IGNORE
			digit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			digit.position = Vector2(247+100*i,9)
			digit.size = Vector2(100,153)
			add_child(digit)
			digits.append(digit)
		var number := int(text[i])
		digits[i].texture = region(Rect2(Vector2(number*102,369),DIGIT_SIZE[number]))
		digits[i].visible = sheet!=null
	for i in range(text.length(),digits.size()):
		digits[i].hide()

func announce(count:int):
	if count>=0:
		text = str(count)
		render_digits()
	background.modulate.a = 1
	show()
	age = 0.0

func advance(delta:float):
	if not visible:
		return
	age += delta
	# Unity's alpha update targets only the background, even while iterating the digits.
	background.modulate.a = clampf(6-age,0,1)
	if age>=6:
		hide()
