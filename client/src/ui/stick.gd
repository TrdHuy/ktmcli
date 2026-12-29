extends Node2D
# Cần điều khiển (KiemTheMobile#409). Game giữ vị trí và giá trị của cần, ở đây chỉ lo hình: hiện rõ khi chạm, núm theo ngón tay,
# cung sáng theo hướng kéo, thả ra thì mờ êm. Dời node và đổi tham số nên không vẽ lại gì.
const REST := 0.62                                           # độ rõ lúc không ai chạm
const SPREAD := 1.3                                          # stick_light.gdshader vẽ rộng hơn vành bấy nhiêu
var base := Sprite2D.new()
var arc := ColorRect.new()
var knob := Sprite2D.new()
var held := false
var home := Vector2.ZERO
var fade:Tween
var diameter := 0.0

func _init():
	var material := ShaderMaterial.new()
	material.shader = preload("stick_light.gdshader")
	arc.material = material
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.hide()
	modulate.a = REST
	for part in [base,arc,knob]:
		add_child(part)

# data: pad.gd presentation(). alpha là 1 khi có ngón tay đang giữ.
func refresh(data:Dictionary,textures:Dictionary):
	wear(base,textures.get("Joytick"),data.diameter)
	wear(knob,textures.get("Joytick_Click"),data.handle)
	if diameter!=data.diameter:
		diameter = data.diameter
		arc.size = Vector2.ONE*diameter*SPREAD
		arc.position = -arc.size/2
	if held!=(data.alpha==1.0):
		held = not held
		if held:
			grab(data.center)
		else:
			home = data.center
			let_go()
	if held:
		position = data.center
		if knob.position!=data.offset:
			knob.position = data.offset
			aim(data.offset*2/diameter)
	elif home!=data.center or position!=home and not (fade and fade.is_running()):
		home = data.center                                   # đổi cỡ màn, hoặc lần đầu hiện
		if fade:
			fade.kill()
		settle()
		modulate.a = REST

func wear(part:Sprite2D,picture:Texture2D,extent:float):
	if picture and (part.texture!=picture or not is_equal_approx(part.scale.x*picture.get_width(),extent)):
		part.texture = picture
		part.scale = Vector2.ONE*extent/picture.get_size()

func aim(value:Vector2):
	arc.material.set_shader_parameter("aim",value)

func grab(point:Vector2):
	if fade:
		fade.kill()
	position = point
	knob.position = Vector2.ZERO
	aim(Vector2.ZERO)
	glow(1.0)
	arc.show()
	knob.self_modulate = Color(1.25,1.2,1.08)
	fade = create_tween()
	fade.tween_property(self,"modulate:a",1.0,0.08)

func glow(value:float):
	arc.material.set_shader_parameter("hold",value)

# Núm trượt về giữa và cần mờ dần tại chỗ vừa thả, rồi hiện lại ở chỗ nghỉ.
func let_go():
	if fade:
		fade.kill()
	knob.self_modulate = Color.WHITE
	fade = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade.tween_property(knob,"position",Vector2.ZERO,0.14)
	fade.parallel().tween_method(aim,arc.material.get_shader_parameter("aim"),Vector2.ZERO,0.14)
	fade.parallel().tween_method(glow,1.0,0.0,0.14)
	if position.distance_to(home)>diameter*0.1:
		fade.tween_property(self,"modulate:a",0.0,0.16)
	fade.tween_callback(settle)
	fade.tween_property(self,"modulate:a",REST,0.25)

func settle():
	position = home
	knob.position = Vector2.ZERO
	arc.hide()
