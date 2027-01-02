# Chuỗi tân thủ trên màn chính (KiemTheMobile#517): nút Đổi võ học cạnh bảng nhiệm vụ và câu thoại trên khung chat. Câu thoại không chặn tay.
extends Control

const ART := ["chung/nhan_nho","chung/khung_toi"]
const WIDE := 620.0                                         # vừa khoảng trống giữa nút khóa và nút đổi vũ khí
const PAD := Vector2(34,16)

var change := Button.new()
var strip := Panel.new()
var speaker := Label.new()
var words := Label.new()
var kit = null
var events := []
var seen = null
var left := 0.0                # giây còn hiện của câu đang nói

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	change.text = "Đổi võ học"
	change.focus_mode = FOCUS_NONE
	change.size = Vector2(214,68)
	change.pressed.connect(func(): events.append({"op":"dojo","action":"open"}))
	change.hide()
	strip.hide()
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	for label in [speaker,words]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		strip.add_child(label)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for node in [change,strip]:
		add_child(node)

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.button(change,"chung/nhan_nho",30)
	strip.add_theme_stylebox_override("panel",kit.box("chung/khung_toi",0.45))
	kit.write(speaker,kit.SECTION,30,Color("ffd77a"))
	kit.write(words,kit.TEXT,30,Color("fff3d0"))

# Một câu hiện đủ lâu để đọc hết.
static func reading(text:String) -> float:
	return clampf(2.5+text.length()*0.07,4.0,12.0)

# place: góc trên trái của nút. chat: khung chat, câu thoại nằm ngay trên nó.
func refresh(dojo,playing:bool,can_change:bool,delta:float,fit:float,place:Vector2,chat:Rect2,view:Vector2):
	if not is_same(dojo,seen):
		seen = dojo
		if dojo==null:
			left = 0.0
		elif dojo.line:
			speaker.text = dojo.speaker
			words.text = dojo.line
			left = reading(dojo.line)
	change.visible = can_change and dojo!=null and dojo.stage>0
	change.scale = Vector2.ONE*fit
	change.position = place
	strip.visible = playing and left>0
	if not playing:
		return
	left = maxf(0,left-delta)
	if not strip.visible:
		return
	var head := 44.0 if speaker.text else 0.0
	speaker.position = PAD
	speaker.size = Vector2(WIDE-PAD.x*2,40)
	words.position = PAD+Vector2(0,head)
	words.size.x = WIDE-PAD.x*2
	words.size.y = words.get_minimum_size().y
	strip.size = Vector2(WIDE,PAD.y*2+head+words.size.y)
	strip.scale = Vector2.ONE*fit
	strip.modulate.a = minf(1,left/0.3)
	var foot := chat.position.y if chat.has_area() else view.y
	strip.position = Vector2((chat.get_center().x if chat.has_area() else view.x/2)-WIDE*fit/2,foot-10*fit-strip.size.y*fit)
