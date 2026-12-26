extends HBoxContainer

# Order follows MoneyType and the session's four balances. A long amount shrinks,
# because a balance without its last digits reads as another number.
const Fit = preload("fit_text.gd")
const SPRITES := ["Icon_BacKhoa","Icon_Bac","Icon_Gold","Icon_GoldKhoa"]
var picture := TextureRect.new()
var value := Label.new()
var largest := 15
# Boxes in one grid share the size of the longest amount.
var shared := 15
var text:String:
	get: return value.text

static func sprite(kind:int,textures:Dictionary) -> Texture2D:
	return textures.get("token_"+SPRITES[kind]) if kind>=0 and kind<SPRITES.size() else null

func _init(font_size:=15):
	largest = font_size
	shared = font_size
	size_flags_horizontal = SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2.ONE*(font_size+7)
	picture.hide()
	add_child(picture)
	value.clip_text = true
	value.size_flags_horizontal = SIZE_EXPAND_FILL
	value.add_theme_font_size_override("font_size",font_size)
	add_child(value)

func update_amount(kind:int,labels:Array,textures:Dictionary):
	var label:String = labels[kind] if kind>=0 and kind<labels.size() and kind<SPRITES.size() else ""
	if value.text!=label:
		value.text = label
		value.tooltip_text = label
	var image := sprite(kind,textures) if not label.is_empty() else null
	if picture.texture!=image:
		picture.texture = image
		picture.visible = image!=null
	shrink()

func _notification(what:int):
	if what==NOTIFICATION_RESIZED:
		shrink()

func points(width:float) -> int:
	var room := width-(picture.custom_minimum_size.x+get_theme_constant("separation") if picture.visible else 0.0)
	if room<=0 or value.text.is_empty():
		return largest
	return Fit.points(value.get_theme_font("font"),value.text,Vector2(room,INF),largest,8,false)

func shrink():
	value.add_theme_font_size_override("font_size",mini(shared,points(size.x)))
