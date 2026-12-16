extends RefCounted

const Priority = preload("res://game/world/priority.gd")
const INFINITY := 2147483647
var links := {}
var mode := str(ProjectSettings.get_setting("ktmcore/navigation","script"))
var bridge:RefCounted
var reported := false

func _init():
	if mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmNavigation"):
			bridge = ClassDB.instantiate(&"KtmNavigation") as RefCounted
		else:
			push_error("KTM_ROUTE missing extension")


func add(from_id:int,to_id:int,weight:int):
	if bridge:
		if not bridge.add_link(from_id,to_id,weight):
			push_error("KTM_ROUTE invalid link")
			return
		if mode=="native":
			return
	if not links.has(from_id):
		links[from_id] = []
	if not links.has(to_id):
		links[to_id] = []
	links[from_id].append(Vector2i(to_id,weight))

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
	if not bridge:
		return script_path(start,goals,linear)
	var result:Array[int] = []
	result.assign(bridge.maps(start,PackedInt32Array(goals),linear))
	if mode=="compare":
		var reference := script_path(start,goals,linear)
		if result!=reference:
			push_error("KTM_ROUTE mismatch maps")
		result = reference
	if not reported and result.size()>1:
		print("KTM_ROUTE ",mode," maps")
		reported = true
	return result

func script_path(start:int,goals:Array,linear:bool=false) -> Array[int]:
	var result:Array[int] = []
	if not links.has(start) or goals.is_empty():
		return result
	var queue := Priority.new()
	var visited := {}
	var parent := {}
	var ids := links.keys()
	for id in ids:
		queue.append(id,0 if id==start else INFINITY)
	while not queue.ids.is_empty():
		var current:int = closest(queue.weights,ids,visited) if linear else queue.pop()
		if current<0 or queue.weights[current]==INFINITY:
			break
		visited[current] = true
		if goals.size()==1 and current==int(goals[0]):
			break
		for edge:Vector2i in links[current]:
			var cost:int = queue.weights[current]+edge.y
			if cost<queue.weights[edge.x]:
				parent[edge.x] = current
				queue.update(edge.x,cost)
	var node := closest(queue.weights,goals)
	while node!=-1:
		result.append(node)
		node = parent.get(node,-1)
	result.reverse()
	return result
