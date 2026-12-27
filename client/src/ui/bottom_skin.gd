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

# Hình mới không có chữ sẵn như hình cũ.
var kit = null
var caption = null                                           # chữ dưới hình, chỉ bộ mới mới có

func write(next,text:String):
	kit = next
	caption = text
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
		if caption:
			var points := roundi(size.x*0.26)
			kit.inscribe(self,caption,Vector2(-size.x*0.12,size.y*0.87),size.x*1.24,points,Color(kit.CREAM,color.a))
	if marked:
		if dot:
			draw_texture_rect(dot,Rect2(Vector2(0.68,0)*size,size*0.32),false)
		else:
			draw_circle(Vector2(0.84,0.16)*size,size.x*0.12,Color("d82c27"))
