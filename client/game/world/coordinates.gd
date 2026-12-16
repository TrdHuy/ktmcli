extends RefCounted

# Vector2i / Vector2 supply value semantics, component access, equality and offset.
# The packed constructor treats only the high half as signed.
static func unpack(word:int) -> Vector2i:
	var high := (word >> 16) & 0xffff
	return Vector2i(word & 0xffff,high-65536 if high>=32768 else high)

# Match checked Int32 conversion. A null result represents OverflowException.
static func fits(point:Vector2) -> bool:
	return point.is_finite() and point.x>=-2147483648.0 and point.x<2147483648.0 and point.y>=-2147483648.0 and point.y<2147483648.0

static func truncate(point:Vector2):
	return Vector2i(point) if fits(point) else null

static func ceiling(point:Vector2):
	return truncate(point.ceil())

static func nearest_even(value:float) -> int:
	var low := floori(value)
	var fraction := value-low
	return low+1 if fraction>0.5 or (fraction==0.5 and low%2!=0) else low

static func nearest(point:Vector2):
	if not fits(point):
		return null
	return Vector2i(nearest_even(point.x),nearest_even(point.y))

static func point_hash(point:Vector2i) -> int:
	return point.x ^ point.y

# Called outside interaction range (>50). Normalize from the actor before
# truncation. Reversing the segment can put the result in a different cell.
static func approach(hero:Vector2,target:Vector2) -> Vector2:
	var delta := target-hero
	return Vector2(Vector2i(hero+delta.normalized()*(delta.length()-45.0)))
