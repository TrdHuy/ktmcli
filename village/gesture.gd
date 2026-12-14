extends RefCounted

const RANGE := 82.0
var owner_finger := -1
var intent := Vector2.ZERO
var octant := 0

func accept(sample: InputEvent, bounds: Vector2, margin:=0.0) -> String:
	var base := Vector2(164+margin, bounds.y-147)
	if sample is InputEventScreenTouch:
		if not sample.pressed:
			if owner_finger == sample.index:
				clear_motion()
			return ""
		if sample.position.distance_to(bounds-Vector2(160+margin,147)) <= 76:
			return "pulse"
		if sample.position.distance_to(Vector2(bounds.x-118-margin,75)) <= 55:
			return "density"
		if sample.position.distance_to(base) <= RANGE*1.5 and owner_finger == -1:
			owner_finger = sample.index
	if sample is InputEventScreenTouch or sample is InputEventScreenDrag:
		if sample.index == owner_finger:
			intent = ((sample.position-base)/RANGE).limit_length()
			if intent.length() > 0.15:
				octant = posmod(roundi(Vector2.DOWN.angle_to(intent)/(PI/4)),8)
			else:
				intent = Vector2.ZERO
	return ""

func clear_motion() -> void:
	owner_finger = -1
	intent = Vector2.ZERO
