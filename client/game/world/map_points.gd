extends RefCounted

const Core = preload("res://game/world/core_spatial.gd")

# Lists keep every label in source order. Static-ID lookups keep the last
# position for each actor, independently for each kind and map.
static func positions(points:Dictionary,kind:String) -> Dictionary:
	if points.has("positions_by_id"):
		return points.positions_by_id.get(kind,{})
	var native := Core.bridge()
	var index := ["npc","monster","gather"].find(kind)
	if not native or index<0:
		return script_positions(points,kind)
	var positions_by_id:Dictionary = native.positions(index,points.get(kind,[]))
	if Core.mode=="native":
		return positions_by_id
	var expected := script_positions(points,kind)
	Core.check("positions",positions_by_id,expected)
	return expected

static func script_positions(points:Dictionary,kind:String) -> Dictionary:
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
