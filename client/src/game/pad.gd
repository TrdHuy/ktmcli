extends RefCounted

# Floating prefab in canvas units. Godot uses a top-left screen origin.
const CANVAS := Vector2(2230,1080)
const AREA := Vector2(600,500)
const ORIGIN := Vector2(300,-300)
const RADIUS := 175.0
const ATTACK := Vector2(368,221)                             # tâm nút đánh, từ góc dưới phải. Trùng HUB của ui/skill_bar.gd
const ATTACK_REACH := 114.0
var owner_finger := -1
var center := Vector2.ZERO
enum Axis { BOTH, HORIZONTAL, VERTICAL }
var axis := Axis.BOTH
var snap_x := false
var snap_y := false
var dead_zone := 0.0:
	# Compare against the same float32 threshold as the original Vector2.
	set(value): dead_zone = Vector2(absf(value),0).x
var handle_range := 1.0:
	set(value): handle_range = absf(value)
var handle := Vector2.ZERO
var intent := Vector2.ZERO
var octant := 0

func canvas_scale(bounds:Vector2) -> float:
	return minf(bounds.x/CANVAS.x,bounds.y/CANVAS.y)

func on_attack(point:Vector2,bounds:Vector2,margin:float) -> bool:
	var scale := canvas_scale(bounds)
	return point.distance_to(bounds-Vector2(margin,0)-ATTACK*scale)<=ATTACK_REACH*scale

func presentation(bounds:Vector2,margin:=0.0) -> Dictionary:
	var scale := canvas_scale(bounds)
	var rest := Vector2(margin,bounds.y)+ORIGIN*scale
	return {"center":center if owner_finger!=-1 else rest,"offset":handle*RADIUS*scale*handle_range,
		"alpha":1.0 if owner_finger!=-1 else 0.3,"diameter":2*RADIUS*scale,"handle":170*scale}

func over_controls(point:Vector2,bounds:Vector2,margin:float) -> bool:
	var area := AREA*canvas_scale(bounds)
	return (Rect2(Vector2(margin,bounds.y-area.y),area).has_point(point)
		or on_attack(point,bounds,margin)
		or point.distance_to(Vector2(bounds.x-118-margin,75))<=55)

func accept(sample: InputEvent, bounds: Vector2, margin:=0.0) -> String:
	if sample is InputEventScreenTouch:
		if not sample.pressed or sample.canceled:
			if owner_finger == sample.index:
				clear_motion()
			return ""
		if on_attack(sample.position,bounds,margin):
			return "pulse"
		if sample.position.distance_to(Vector2(bounds.x-118-margin,75)) <= 55:
			return "density"
		var area := AREA*canvas_scale(bounds)
		if owner_finger == -1 and Rect2(Vector2(margin,bounds.y-area.y),area).has_point(sample.position):
			owner_finger = sample.index
			center = sample.position
			handle = Vector2.ZERO
			intent = Vector2.ZERO
	elif sample is InputEventScreenDrag and sample.index == owner_finger:
		drag((sample.position-center)/(RADIUS*canvas_scale(bounds)))
		if not intent.is_zero_approx():
			octant = posmod(roundi(Vector2.DOWN.angle_to(intent)/(PI/4)),8)
	return ""

# The knob follows the analog value, even when the output axes snap.
func drag(value:Vector2):
	if axis==Axis.HORIZONTAL:
		value.y = 0
	elif axis==Axis.VERTICAL:
		value.x = 0
	handle = value.limit_length() if value.length()>dead_zone else Vector2.ZERO
	intent = handle
	if not (snap_x or snap_y) or handle==Vector2.ZERO:
		return
	var angle := absf(rad_to_deg(Vector2.UP.angle_to(handle)))
	if snap_x:
		intent.x = 0.0 if axis==Axis.BOTH and (angle<22.5 or angle>157.5) else signf(handle.x)
	if snap_y:
		intent.y = 0.0 if axis==Axis.BOTH and angle>67.5 and angle<112.5 else signf(handle.y)

func clear_motion() -> void:
	handle = Vector2.ZERO
	owner_finger = -1
	intent = Vector2.ZERO
