extends Control
# Mặt tròn của nút Khinh công (KiemTheMobile#509), ghép từ ba hình có sẵn: nền ô trống, người chạy của nút thoi, vòng nút phụ.
const GROUND := "hud/nen_ky_nang_trong"
const RUNNER := "hud/nut_khinh_cong"
const DISC := 104.0/140                                      # đường kính hình so với cạnh nút, nút rộng bằng vùng chạm
var kit
var ring := ""

func _init(next_kit,next_ring:String):
	kit = next_kit
	ring = next_ring
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	var runner:TextureRect = kit.picture(RUNNER,Rect2())
	runner.material = ShaderMaterial.new()
	runner.material.shader = preload("cut_glyph.gdshader")
	for side in [SIDE_LEFT,SIDE_TOP]:
		runner.set_anchor(side,(1-DISC)/2,false,false)
	for side in [SIDE_RIGHT,SIDE_BOTTOM]:
		runner.set_anchor(side,(1+DISC)/2,false,false)
	for side in 4:
		runner.set_offset(side,0)
	add_child(runner)

func _draw():
	var extent := size.x*DISC
	draw_texture_rect(kit.image(GROUND),Rect2(size/2-Vector2.ONE*extent/2,Vector2.ONE*extent),false)
	draw_texture_rect(kit.image(ring),kit.around(ring,size/2,extent),false)
