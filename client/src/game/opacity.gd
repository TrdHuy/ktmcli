extends RefCounted

const INTERVAL := 200
var next_sample:int
var concealed := false
var alpha := 1.0
# Ô đang đứng là vùng khuất. cleared: nhân vật đứng sau tán cây đã mờ, bỏ phần làm mờ này để khỏi mờ hai lần.
var shaded := false
var cleared := false
# World Y in the same units as item sorting. A coordinate write supplies
# only XY, resetting Z until the next background sample sets Y / 10000.
var depth := 0.0
var sampled_at := Vector2.INF

func observe(point:Vector2,writing:bool):
	if writing or point!=sampled_at:
		depth = 0.0

func _init(now:int=Time.get_ticks_msec()):
	next_sample = now+INTERVAL

func sample(now:int,point:Vector2,zones:PackedByteArray,side:int,writing:=false):
	observe(point,writing)
	if now<next_sample:
		return
	next_sample = now+INTERVAL
	apply_cell(point,zones,side)

func apply_cell(point:Vector2,zones:PackedByteArray,side:int):
	sampled_at = point
	depth = point.y
	if side<=0 or zones.size()!=side*side:
		return
	var cell := Vector2i(point/20.0)
	if not Rect2i(0,0,side,side).has_point(cell):
		return
	# Concealment limits the original alpha. Terrain bit zero halves that limit.
	var limit := 0.5 if concealed else 1.0
	shaded = zones[cell.x*side+cell.y]&1!=0
	alpha = limit*0.5 if shaded else limit

func shown() -> float:
	return alpha*2.0 if cleared and shaded else alpha

func tint(color:Color) -> Color:
	return Color(color,shown())
