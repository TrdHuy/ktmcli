extends ColorRect
# Vòng sáng hồi máu, nằm giữa mặt đất và nhân vật. Không có lần hồi nào thì ẩn.
const SIDE := Vector2(260,234)
const FOOT := 5.0/6
const LIFE := 650.0
var start := 0

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIDE
	material = ShaderMaterial.new()
	material.shader = preload("heal_ring.gdshader")
	hide()

func play(now:int):
	start = now
	show()

func follow(now:int,foot:Vector2):
	if not visible:
		return
	var age := (now-start)/LIFE
	if age>=1:
		hide()
		return
	position = foot-Vector2(SIDE.x/2,SIDE.y*FOOT)
	material.set_shader_parameter("age",age)
