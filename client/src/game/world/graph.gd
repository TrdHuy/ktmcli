extends RefCounted

const INFINITY := 2147483647
var bridge:RefCounted
var reported := false

func _init():
	bridge = KtmNavigation.new()

func add(from_id:int,to_id:int,weight:int):
	if not bridge.add_link(from_id,to_id,weight):
		push_error("KTM_ROUTE invalid link")
		return

func closest(distances:Dictionary,choices:Array,visited:Dictionary={}) -> int:
	var best := INFINITY
	var result := -1
	for choice in choices:
		var id := int(choice)
		if not visited.has(id) and distances.get(id,INFINITY)<best:
			best = distances[id]
			result = id
	return result

func path(start:int,goals:Array,linear:bool=false) -> Array[int]:
	var result:Array[int] = []
	result.assign(bridge.maps(start,PackedInt32Array(goals),linear))
	if not reported and result.size()>1:
		print("KTM_ROUTE native maps")
		reported = true
	return result
