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

enum Action { WALK, WAIT, RETRY, STOP, NPC, ITEM }

static func action(link:Array,position:Vector2) -> int:
	if link[6]==1 and link[2]==-1 and link[3]==-1:
		return Action.ITEM
	var npc:bool = link[6]==10
	if position.distance_to(Vector2(link[2],link[3]))>(40 if npc else 10):
		return Action.WALK
	if npc:
		return Action.NPC
	return Action.WAIT if link[6]==100 else Action.ITEM

static func wait_action(now:float,deadline:float,retried:bool) -> int:
	if now<deadline:
		return Action.WAIT
	return Action.STOP if retried else Action.RETRY

func edge(start:int,goal:int,point:Vector2) -> Array:
	var candidates := []
	if selected!=-1:
		for index in definitions.items[str(selected)]:
			candidates.append_array(definitions.sets[int(index)])
	candidates.append_array(definitions.common)
	var best := []
	var distance := INF
	for link in candidates:
		if link[0]!=start or link[1]!=goal:
			continue
		var d := point.distance_to(Vector2(link[2],link[3]))
		if best.is_empty() or link[6]<best[6] or (link[6]==best[6] and d<distance):
			best = link
			distance = d
	return best
