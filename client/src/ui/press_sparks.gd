extends CanvasLayer
# Quầng sáng dưới ngón tay và vòng sáng lan ra khi nhả, vẽ trên mọi bảng. Không nhận chạm.

const TINT := Color(1.0,0.86,0.5)
var board := Node2D.new()
var glow := radial([0.0,0.35,1.0],[0.62,0.34,0.0])
var ring := radial([0.0,0.62,0.86,1.0],[0.0,0.05,0.9,0.0])
var glows := []
var rings := []

func _init():
	layer = 100
	add_child(board)
	board.draw.connect(draw)
	hide()

static func radial(stops:Array,alphas:Array) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(stops)
	ramp.colors = PackedColorArray(alphas.map(func(alpha): return Color(TINT,alpha)))
	var texture := GradientTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5,0.5)
	texture.fill_to = Vector2(1.0,0.5)
	texture.gradient = ramp
	return texture

# held: [tâm, bán kính]; spreading: [tâm, bán kính, phần đã đi 0–1].
func display(held:Array,spreading:Array):
	if held.is_empty() and spreading.is_empty() and not visible:
		return
	glows = held
	rings = spreading
	visible = not (glows.is_empty() and rings.is_empty())
	board.queue_redraw()

func draw():
	for spot in glows:
		stamp(glow,spot[0],spot[1]*1.25,1.0)
	for spot in rings:
		var part:float = spot[2]
		stamp(glow,spot[0],spot[1]*lerpf(1.25,1.5,part),(1.0-part)*0.8)
		stamp(ring,spot[0],spot[1]*lerpf(0.5,1.55,ease(part,0.45)),1.0-part)

func stamp(texture:Texture2D,center:Vector2,radius:float,alpha:float):
	board.draw_texture_rect(texture,Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,alpha))
