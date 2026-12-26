# Xếp hiệu ứng và ô đánh dấu vào danh sách vẽ. Tọa độ trên map, trục Y hướng lên.
extends RefCounted

const MARK_TINT := Color(1.0,0.72823006,0.0,1.0)

static func effects(units:Array,rows:Array,origin:Vector2):
	for effect in rows:
		var point:Vector2 = origin+effect.point*Vector2(1,-1)
		# Resolve the body layer relative to an actor at the same Y without moving the art.
		point.y += -0.09 if effect.ground else 0.09
		units.append([point,effect])

static func marks(units:Array,rows:Array,origin:Vector2):
	for mark in rows:
		units.append([origin+mark.point*Vector2(1,-1),mark])

# The prefab uses the built-in sliced square, centered on the supplied point.
static func bounds(center:Vector2,mark:Dictionary) -> Rect2:
	return Rect2(center-mark.size*0.5,mark.size)
