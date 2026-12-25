extends Control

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
		var at := (project(row.screen)-Vector2(300,font.get_descent(points))).round()
		draw_string_outline(font,at,row.text,HORIZONTAL_ALIGNMENT_CENTER,600,points,maxi(1,roundi(5*ratio)),Color("16120f"))
		draw_string(font,at,row.text,HORIZONTAL_ALIGNMENT_CENTER,600,points,row.color)
