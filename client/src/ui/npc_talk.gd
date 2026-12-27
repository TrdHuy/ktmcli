extends Button
# Nút nói chuyện hiện khi đứng gần một NPC.

const Spans = preload("name_spans.gd")
const ART := ["chung/nut_nho"]
var current := 0
var requested := 0
var kit = null                                               # bộ Thủy Mặc, xem kit.gd

func _ready():
	hide()
	position = Vector2(700,380)
	size = Vector2(198,52)
	clip_text = true
	pressed.connect(func():requested = current)

func dress(next):
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.button(self,ART[0],LARGEST)

const LARGEST := 28

func display(target:Dictionary,available:bool):
	current = target.get("id",0)
	visible = available and current>0
	var caption := Spans.plain(target.get("name",""))
	if text!=caption:
		text = caption
		if kit:
			add_theme_font_size_override("font_size",kit.Fit.points(kit.font(kit.TITLE),text,size-Vector2(28,0),LARGEST,14,false))
	if not visible:
		requested = 0

func take() -> int:
	var result := requested
	requested = 0
	return result
