extends RefCounted

# Floating prefab in canvas units. Godot uses a top-left screen origin.
const CANVAS := Vector2(2230,1080)
const AREA := Vector2(600,500)
const ORIGIN := Vector2(300,-300)
const RADIUS := 175.0
var owner_finger := -1
var center := Vector2.ZERO
var intent := Vector2.ZERO
var octant := 0

func canvas_scale(bounds:Vector2) -> float:
	return minf(bounds.x/CANVAS.x,bounds.y/CANVAS.y)

func presentation(bounds:Vector2,margin:=0.0) -> Dictionary:
	var scale := canvas_scale(bounds)
	var rest := Vector2(margin,bounds.y)+ORIGIN*scale
	return {"center":center if owner_finger!=-1 else rest,"offset":intent*RADIUS*scale,
		"alpha":1.0 if owner_finger!=-1 else 0.3,"diameter":2*RADIUS*scale,"handle":170*scale}

func over_controls(point:Vector2,bounds:Vector2,margin:float) -> bool:
	var area := AREA*canvas_scale(bounds)
	return (Rect2(Vector2(margin,bounds.y-area.y),area).has_point(point)
		or point.distance_to(bounds-Vector2(160+margin,147))<=76
		or point.distance_to(Vector2(bounds.x-118-margin,75))<=55)

func accept(sample: InputEvent, bounds: Vector2, margin:=0.0) -> String:
	if sample is InputEventScreenTouch:
		if not sample.pressed or sample.canceled:
			if owner_finger == sample.index:
				clear_motion()
			return ""
		if sample.position.distance_to(bounds-Vector2(160+margin,147)) <= 76:
			return "pulse"
		if sample.position.distance_to(Vector2(bounds.x-118-margin,75)) <= 55:
			return "density"
		var area := AREA*canvas_scale(bounds)
		if owner_finger == -1 and Rect2(Vector2(margin,bounds.y-area.y),area).has_point(sample.position):
			owner_finger = sample.index
			center = sample.position
			intent = Vector2.ZERO
	elif sample is InputEventScreenDrag and sample.index == owner_finger:
		intent = ((sample.position-center)/(RADIUS*canvas_scale(bounds))).limit_length()
		if not intent.is_zero_approx():
			octant = posmod(roundi(Vector2.DOWN.angle_to(intent)/(PI/4)),8)
	return ""

func clear_motion() -> void:
	owner_finger = -1
	intent = Vector2.ZERO
