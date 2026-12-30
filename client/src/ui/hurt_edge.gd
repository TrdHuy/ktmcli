extends Control
# Rìa màn ửng đỏ khi nhân vật trúng đòn, đậm hơn khi bị bạo kích (KiemTheMobile#430). Nằm dưới HUD và ẩn khi không có gì.
# Trúng đòn dồn dập thì giữ một mức đỏ đều chứ không nháy theo từng đòn: đòn sau tới trong lúc còn đỏ sẽ giữ mức thêm một nhịp.
const REACH := 0.2
const HIT := Vector2(0.1,0.32)                              # độ đậm của đòn nhẹ nhất và đòn từ HEAVY máu trở lên
const HEAVY := 0.12
const FAINT := 0.005                                         # đòn dưới 0,5% máu thì không ửng
const CRIT := 0.8
const RISE := 60.0                                           # mili giây
const FADE := 450.0
const HOLD := 450
var calm := false                                            # giảm chuyển động (#416): không ửng đỏ
var power := 0.0
var goal := 0.0
var until := 0
var last := 0

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = preload("hurt_edge.gdshader")
	material.set_shader_parameter("reach",REACH)
	hide()

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)

static func hurts(hit:Dictionary,vitals:Dictionary) -> bool:
	return hit.leader and hit.taken and hit.kind>=4 and vitals.has("limits") and hit.amount>=maxf(1,vitals.limits[0]*FAINT)

func refresh(hits:Array,vitals:Dictionary,now:int):
	if not calm:
		for hit in hits:
			if hurts(hit,vitals):
				redden(CRIT if hit.kind==5 else lerpf(HIT.x,HIT.y,minf(1,hit.amount/(vitals.limits[0]*HEAVY))),now)
	if visible:
		fade(now)
	last = now

func redden(next:float,now:int):
	# Còn đỏ thì giữ thêm một nhịp, chưa đỏ thì lên rồi tan ngay.
	until = maxi(until,now+(HOLD if visible else int(RISE)))
	goal = maxf(goal,next)
	if not visible:
		last = now
		show()

func fade(now:int):
	if now>=until and power>=goal:
		goal = 0.0
	power = move_toward(power,goal,(now-last)*(1/RISE if goal>power else CRIT/FADE))
	if maxf(power,goal)<=0:
		hide()
	material.set_shader_parameter("power",power)

func _draw():
	var deep := REACH*minf(size.x,size.y)
	material.set_shader_parameter("view",size)
	for box in [Rect2(0,0,size.x,deep),Rect2(0,size.y-deep,size.x,deep),Rect2(0,deep,deep,size.y-2*deep),Rect2(size.x-deep,deep,deep,size.y-2*deep)]:
		draw_rect(box,Color.WHITE)
