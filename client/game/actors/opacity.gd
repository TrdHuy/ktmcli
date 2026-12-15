extends RefCounted

const INTERVAL := 200
var next_sample:int
var concealed := false
var alpha := 1.0

func _init(now:int=Time.get_ticks_msec()):
	next_sample = now+INTERVAL

func sample(now:int,point:Vector2,zones:PackedByteArray,side:int):
	if now<next_sample:
		return
	next_sample = now+INTERVAL
	apply_cell(point,zones,side)

func apply_cell(point:Vector2,zones:PackedByteArray,side:int):
	if side<=0 or zones.size()!=side*side:
		return
	var cell := Vector2i(point/20.0)
	if not Rect2i(0,0,side,side).has_point(cell):
		return
	# Concealment limits the original alpha. Terrain bit zero halves that limit.
	var limit := 0.5 if concealed else 1.0
	alpha = limit*0.5 if zones[cell.x*side+cell.y]&1 else limit

func tint(color:Color) -> Color:
	return Color(color,alpha)
