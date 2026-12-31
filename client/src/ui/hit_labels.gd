extends Control

const WIDTH := 1200.0
const EDGE := Color("16120f")
# Số của chính mình (hàng có "rise") nằm giữa, trên nhãn đầu. Sát thương mình gây lên quái đứng sát thì dạt sang phía con quái cho khỏi đè:
# khoảng dạt đủ cho nửa số to nhất của mình, REACH là các mức quái đứng cao hơn mình mà số của nó còn đi qua chỗ này.
const OWN_HALF := 110.0
const REACH := [-80.0,-50.0,200.0,240.0]
const LIFT := 150.0                                          # nhãn đầu chưa hiện thì tính từ chân
var rows := []
var anchor := Vector2.ZERO
var zoom := 1.0
var hero = null                                              # chân mình trên bản đồ, chưa có khung nào thì null
var crown = null                                             # giữa đỉnh nhãn đầu của mình trên màn
var figures:Font                                             # số của mình, gói chưa có font riêng thì dùng font nội dung
var digits := FontVariation.new()
var words := FontVariation.new()

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for font in [digits,words]:
		font.base_font = get_theme_default_font()
		font.variation_embolden = 0.6
	digits.variation_transform = Transform2D(Vector2.RIGHT,Vector2(-0.2,1),Vector2.ZERO)
	hide()

func dress(kit):
	if kit.font(kit.TEXT):
		for font in [digits,words]:
			font.base_font = kit.heavy(kit.TEXT)
			font.variation_embolden = 0.0 if font.base_font is FontFile else 0.6
	figures = kit.font("font/SoMau")

func display(data:Dictionary,top=null):
	rows = data.get("hits",[])
	visible = not rows.is_empty()
	if visible:
		anchor = data.get("focus",Vector2.ZERO)
		zoom = data.get("zoom",1.0)
		hero = data.get("hero")
		crown = top
		queue_redraw()

func project(position_in_view:Vector2) -> Vector2:
	return anchor+(position_in_view-anchor)*zoom

# Dạt ngang của số thuộc người khác, tính bằng px màn hình.
func aside(row:Dictionary,at:Vector2,ratio:float) -> float:
	if row.has("aside"):
		return row.aside*ratio
	if hero==null or not row.has("point") or row.get("leader",false):
		return 0.0
	var up:float = (row.point.y-hero.y)*zoom
	var near := clampf(inverse_lerp(REACH[0],REACH[1],up),0,1)*clampf(inverse_lerp(REACH[3],REACH[2],up),0,1)
	var room:float = (OWN_HALF+row.text.length()*row.size*0.3)*ratio*near
	var gap:float = at.x-anchor.x
	return maxf(0,room-absf(gap))*(-1.0 if gap<0 else 1.0)

func _draw():
	var ratio := minf(size.x/2230,size.y/1080)
	for row in rows:
		var mine:bool = row.has("rise")
		var font:Font = (figures if figures else digits) if mine else digits if row.number else words
		var points := maxi(1,roundi(row.size*ratio))
		var at := project(row.screen)
		if mine:
			at = (crown if crown!=null else at-Vector2(0,LIFT*ratio))-Vector2(0,row.rise*ratio)
		else:
			at.x += aside(row,at,ratio)
		draw_set_transform(at.round(),0,Vector2.ONE*row.get("scale",1.0))
		var foot := Vector2(-WIDTH/2,0.0 if mine else -font.get_descent(points))
		draw_string_outline(font,foot,row.text,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,points,maxi(1,roundi((8 if mine else 5)*ratio)),Color(EDGE,row.color.a))
		draw_string(font,foot,row.text,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,points,row.color)
