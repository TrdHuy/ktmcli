extends Control

const WIDTH := 1200.0
const EDGE := Color("16120f")
var rows := []
var anchor := Vector2.ZERO
var zoom := 1.0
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
		digits.base_font = kit.font(kit.TEXT)
		words.base_font = kit.font(kit.TEXT)

func display(data:Dictionary):
	rows = data.get("hits",[])
	visible = not rows.is_empty()
	if visible:
		anchor = data.get("focus",Vector2.ZERO)
		zoom = data.get("zoom",1.0)
		queue_redraw()

func project(position_in_view:Vector2) -> Vector2:
	return anchor+(position_in_view-anchor)*zoom

func _draw():
	var ratio := minf(size.x/2230,size.y/1080)
	for row in rows:
		var font := digits if row.number else words
		var points := maxi(1,roundi(row.size*ratio))
		var at := (project(row.screen)+Vector2(row.get("aside",0)*ratio,0)).round()
		draw_set_transform(at,0,Vector2.ONE*row.get("scale",1.0))
		var foot := Vector2(-WIDTH/2,-font.get_descent(points))
		draw_string_outline(font,foot,row.text,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,points,maxi(1,roundi(5*ratio)),Color(EDGE,row.color.a))
		draw_string(font,foot,row.text,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,points,row.color)
