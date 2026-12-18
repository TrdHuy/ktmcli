extends RefCounted

static var spatial_core := KtmSpatial.new()

# Vector2i / Vector2 supply value semantics, component access, equality and offset.
# The packed constructor treats only the high half as signed.
static func unpack(word:int) -> Vector2i:
	var high := (word >> 16) & 0xffff
	return Vector2i(word & 0xffff,high-65536 if high>=32768 else high)

# Match checked Int32 conversion. A null result represents OverflowException.
static func fits(point:Vector2) -> bool:
	return point.is_finite() and point.x>=-2147483648.0 and point.x<2147483648.0 and point.y>=-2147483648.0 and point.y<2147483648.0

static func truncate(point:Vector2):
	return spatial_core.truncate_point(point)

static func ceiling(point:Vector2):
	return spatial_core.ceiling(point)

static func nearest(point:Vector2):
	return spatial_core.nearest(point)

static func point_hash(point:Vector2i) -> int:
	return point.x ^ point.y

# Called outside interaction range (>50). Normalize from the actor before
# truncation. Reversing the segment can put the result in a different cell.
static func approach(hero:Vector2,target:Vector2) -> Vector2:
	var goal = spatial_core.approach(hero,target)
	return goal if goal!=null else hero
