extends Control
# Hai bên màn đỏ lên khi nhân vật trúng đòn, đậm gấp đôi khi bị bạo kích (KiemTheMobile#430). Hình, độ đậm, nhịp tắt lấy từ video mẫu của Owner.
# Phủ lên HUD nhưng nằm dưới mọi cửa sổ, không nhận chạm, ẩn khi không có gì. Trúng đòn dồn dập thì giữ một mức đỏ đều chứ không nháy theo
# từng đòn: đòn sau tới trong lúc còn đỏ sẽ giữ mức thêm một nhịp. Máu thấp thì đỏ nhẹ theo nhịp thở cho tới khi hồi qua ngưỡng, mỗi khung chỉ
# đổi một tham số shader.
const Meters = preload("meters.gd")
const DoMuc = preload("do_muc.gd")
const HIT := Vector2(0.2,0.5)                               # độ đậm của đòn nhẹ nhất và đòn từ HEAVY máu trở lên
const HEAVY := 0.12
const FAINT := 0.005                                         # đòn dưới 0,5% máu thì không ửng
const CRIT := 1.0
const RISE := 60.0                                           # mili giây
const FADE := 480.0
const HOLD := 450
const STEPS := 12
const BREATH := Vector2(0.2,0.38)                            # mức đỏ lúc máu thấp
const CYCLE := 1800.0
var calm := false                                            # giảm chuyển động (#416): không ửng theo đòn, máu thấp thì đỏ đứng yên
var level := 0.0                                             # độ đậm của đòn đang hiện
var goal := 0.0
var phase := 0.0                                             # 1 lúc vừa trúng, 0 khi tắt
var power := 0.0
var low := false
var until := 0
var last := 0

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = preload("hurt_edge.gdshader")
	hide()

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)

static func hurts(hit:Dictionary,vitals:Dictionary) -> bool:
	return hit.leader and hit.taken and hit.kind>=4 and vitals.has("limits") and hit.amount>=maxf(1,vitals.limits[0]*FAINT)

func refresh(hits:Array,vitals:Dictionary,now:int):
	if DoMuc.tat("ria"):
		phase = 0.0
		hide()
		return
	low = Meters.low(vitals)
	if phase>0:
		fade(now-last,now)
	last = now
	var next := 0.0
	for hit in hits if not calm else []:
		if hurts(hit,vitals):
			next = maxf(next,CRIT if hit.kind==5 else lerpf(HIT.x,HIT.y,minf(1,hit.amount/(vitals.limits[0]*HEAVY))))
	if next:
		redden(next,now)
	if not low and phase<=0:
		hide()
		return
	show()
	power = level*phase*phase
	if low:
		power = maxf(power,BREATH.x if calm else lerpf(BREATH.x,BREATH.y,0.5-0.5*cos(now%int(CYCLE)/CYCLE*TAU)))
	material.set_shader_parameter("power",power)

func redden(next:float,now:int):
	goal = next
	level = maxf(level,next)
	if phase>0:
		until = now+HOLD
	else:
		phase = 1.0

func fade(step:int,now:int):
	level = move_toward(level,goal,step/FADE)                # sau một cú bạo kích, đòn thường kéo mức đỏ về mức của nó
	phase = move_toward(phase,1.0,step/RISE) if now<until else phase-step/FADE
	if phase<=0:
		level = 0.0
		phase = 0.0

# Mỗi bên một dải từ mép màn vào tới chỗ hết đỏ, nên giữa màn không tốn gì.
func _draw():
	material.set_shader_parameter("view",size)
	for side in [-1.0,1.0]:
		var points := PackedVector2Array()
		var order := PackedInt32Array()
		for i in STEPS+1:
			var y := 2.0*i/STEPS-1
			points.append((Vector2(side,y)+Vector2.ONE)/2*size)
			points.append((Vector2(side*sqrt(0.64-0.62*y*y),y)+Vector2.ONE)/2*size)
			if i:
				order.append_array([i*2-2,i*2-1,i*2,i*2-1,i*2+1,i*2])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),order,points,PackedColorArray([Color.WHITE]))
