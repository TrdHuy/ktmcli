extends RefCounted

# Lists keep every label in source order. Static-ID lookups keep the last
# position for each actor, independently for each kind and map.
static func positions(points:Dictionary,kind:String) -> Dictionary:
	if points.has("positions_by_id"):
		return points.positions_by_id.get(kind,{})
	var result := {}
	for row in points.get(kind,[]):
		result[int(row[0])] = Vector2(row[2],row[3])
	return result

static func indexed(points:Dictionary) -> Dictionary:
	var result := points.duplicate()
	var index := {}
	for kind in ["npc","monster","gather"]:
		index[kind] = positions(points,kind)
	result.positions_by_id = index
	return result
