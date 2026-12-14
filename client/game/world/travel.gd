extends RefCounted

const Graph = preload("res://game/world/graph.gd")
var definitions:Dictionary
var network:RefCounted
var selected := -1
var current = null

func _init(data:Dictionary):
	definitions = data

func find(item:int,start:int,goals:Array):
	var usable:bool = definitions.items.has(str(item))
	var key := item if usable else -1
	if network==null or selected!=key:
		network = Graph.new()
		selected = key
		if usable:
			for index in definitions.items[str(item)]:
				for link in definitions.sets[int(index)]:
					network.add(link[0],link[1],link[6])
		for link in definitions.common:
			network.add(link[0],link[1],link[6])
	var route:Array = network.path(start,goals)
	current = null if route.is_empty() else route
	return current
