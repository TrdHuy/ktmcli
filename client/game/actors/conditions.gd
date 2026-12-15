extends RefCounted

const HURT := 2
const STUN := 6
const ROOT := 9
const CONFUSION := 13
const SHOVE := 14
const PULL := 15
const DISABLED := [HURT,STUN,10,12,SHOVE,PULL,18]
const COLORS := {4:Color("52bfff"),5:Color("ffa229"),11:Color("52bfff"),21:Color("149900")}
var opacity = preload("res://game/actors/opacity.gd").new()
var active := {}
var flight := {}

func move_allowed() -> bool:
	return not active.has(ROOT) and not DISABLED.any(func(key): return active.has(key))

func action_allowed() -> bool:
	return not active.has(CONFUSION) and not DISABLED.any(func(key): return active.has(key))

func steer_allowed() -> bool:
	return move_allowed() and not active.has(CONFUSION)

func tint() -> Color:
	var color := Color.WHITE
	for key in active:
		if COLORS.has(key):
			color = COLORS[key]
	return opacity.tint(color)

func change(row:Dictionary,point:Vector2,motion):
	var key:int = row[2]
	if key<0 or key>=26:
		return
	if row[4]==0:
		active.erase(key)
	elif row[4]==1 and is_finite(row[3]) and row[3]>0:
		active[key] = row[3]
		if not move_allowed():
			motion.cancel()
		if key in [PULL,SHOVE]:
			var target := Vector2(row[5],row[6])
			if target!=point:
				flight = {"from":point,"to":target,"time":0.0,"duration":row[3]}
				motion.facing = posmod(6-floori((rad_to_deg(point.direction_to(target).angle())+22.5)/45.0),8)

func advance(point:Vector2,dt:float) -> Vector2:
	for key in active.keys():
		active[key] -= dt
		if active[key]<=0:
			active.erase(key)
	if not flight:
		return point
	flight.time += dt
	if flight.time>=flight.duration:
		var target:Vector2 = flight.to
		flight = {}
		return target
	return Vector2(Vector2i(flight.from.lerp(flight.to,flight.time/flight.duration)))
