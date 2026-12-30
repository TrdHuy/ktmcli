extends RefCounted
# Quầng đỏ cam quanh thân lúc vừa trúng đòn (KiemTheMobile#430). Node chỉ tạo ở đòn đầu tiên và ẩn khi hết.
const AREA := Rect2(-66,-108,132,132)                       # tính từ chân
var glow:ColorRect

func follow(power:float,foot:Vector2,field:Node):
	if power<=0:
		if glow:
			glow.hide()
		return
	if not glow:
		glow = ColorRect.new()
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.size = AREA.size
		glow.material = ShaderMaterial.new()
		glow.material.shader = preload("hurt_flush.gdshader")
		field.add_child(glow)
		field.move_child(glow,field.stage.get_index()+1)
	glow.show()
	glow.position = foot+AREA.position
	glow.material.set_shader_parameter("power",power)
