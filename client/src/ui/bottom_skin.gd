extends Control

var background:Texture2D
var picture:Texture2D
var dot:Texture2D
var marked := false
var locked := false

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup(base:Texture2D,image:Texture2D,indicator:Texture2D):
	background = base
	picture = image
	dot = indicator
	queue_redraw()

func update(blocked:bool,highlight:bool):
	if locked!=blocked or marked!=highlight:
		locked = blocked
		marked = highlight
		queue_redraw()

func _draw():
	if picture:
		var color := Color(1,1,1,0.5) if locked else Color.WHITE
		if background:
			draw_texture_rect(background,Rect2(Vector2.ZERO,size),false,color)
		draw_texture_rect(picture,Rect2(Vector2.ZERO,size),false,color)
	if marked:
		if dot:
			draw_texture_rect(dot,Rect2(Vector2(0.68,0)*size,size*0.32),false)
		else:
			draw_circle(Vector2(0.84,0.16)*size,size.x*0.12,Color("d82c27"))
