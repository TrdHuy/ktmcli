extends RefCounted

static var spatial_core := KtmSpatial.new()

# Lists keep every label in source order. Static-ID lookups keep the last
# position for each actor, independently for each kind and map.
static func positions(points:Dictionary,kind:String) -> Dictionary:
	if points.has("positions_by_id"):
		return points.positions_by_id.get(kind,{})
	return spatial_core.positions(["npc","monster","gather"].find(kind),points.get(kind,[]))

static func indexed(points:Dictionary) -> Dictionary:
	var result := points.duplicate()
	var index := {}
	for kind in ["npc","monster","gather"]:
		index[kind] = positions(points,kind)
	result.positions_by_id = index
	return result
