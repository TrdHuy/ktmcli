extends ColorRect

const WELFARE := {
	637:"Đang tải dữ liệu phúc lợi nạp thẻ...",
	541:"Đang tải dữ liệu phúc lợi Online...",
	543:"Đang tải dữ liệu phúc lợi đăng nhập 7 ngày...",
	553:"Đang tải dữ liệu phúc lợi đăng nhập tích lũy...",
	634:"Đang tải dữ liệu phúc lợi thăng cấp...",
	850:"Đang tải dữ liệu phúc lợi thẻ tháng..."
}
const RANK := 50076
const GUILD_LAND := 50109
const TERRITORIES := 50123

var spinner := preload("frame_strip.gd").new()
var hint := Label.new()
var waiting := 0
const ART := ["hud/vong_dang_chon"]
var ring:TextureRect                                         # vòng của bộ quay thay cho dải hình cũ

func _init():
	hide()
	color = Color(0,0,0,130.0/255)
	mouse_filter = MOUSE_FILTER_STOP
	add_child(spinner)
	add_child(hint)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("outline_size",3)
	hint.add_theme_font_size_override("font_size",36)

func dress(kit):
	if ring or not kit.ready(ART):
		return
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.caption(hint,40)
	ring = kit.picture(ART[0],Rect2())
	add_child(ring)
	move_child(ring,0)
	spinner.self_modulate.a = 0
	spinner.hide()
	set_process(true)
	circle()

func circle():
	if ring:
		ring.size = spinner.size
		ring.position = spinner.position
		ring.pivot_offset = ring.size/2

func _process(delta:float):
	if ring and visible:
		ring.rotation = fmod(ring.rotation+delta*TAU*0.75,TAU)

func layout(view:Vector2):
	if size==view or view.x<=0 or view.y<=0:
		return
	size = view
	var factor := preload("loading_bar.gd").scale_for(view)
	spinner.size = Vector2(150,150)*factor
	spinner.position = (view-spinner.size)/2
	circle()
	hint.scale = Vector2.ONE*factor
	hint.size = Vector2(view.x/factor-400,50)
	hint.position = (view-hint.size*factor)/2

func begin(intent:Dictionary):
	match intent.op:
		"welfare":
			if intent.action=="close" and WELFARE.has(waiting):
				clear()
			elif intent.action=="open" and WELFARE.has(intent.kind):
				present(intent.kind,WELFARE[intent.kind])
		"people":
			if intent.action=="rank":
				present(RANK,"Đang tải dữ liệu bảng xếp hạng...")
		"guild":
			if intent.action=="land":
				present(GUILD_LAND,"Đang tải dữ liệu lãnh thổ...")
			elif intent.action=="leave_land":
				finish(GUILD_LAND)
		"territories":
			present(TERRITORIES,"Đang truy vấn dữ liệu...")

func present(code:int,text:String):
	waiting = code
	hint.text = text
	show()
	spinner.play()

func finish(code:int):
	if waiting!=0 and code==waiting:
		clear()

func clear():
	waiting = 0
	hide()
	spinner.stop()
