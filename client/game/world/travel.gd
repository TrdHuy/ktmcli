extends RefCounted

const Graph = preload("res://game/world/graph.gd")
var definitions:Dictionary
var network:RefCounted
var prepared := {}
var outgoing := {}
var selected := -1
var current = null

func _init(data:Dictionary):
	definitions = data

# Items with the same ordered set of links share the graph. Preserve
# insertion order for equal-cost paths and for coincident portal positions.
func index_links(links:Array):
	for link in links:
		network.add(link[0],link[1],link[6])
		var source := int(link[0])
		if not outgoing.has(source):
			outgoing[source] = []
		outgoing[source].append(link)

func prepare(item:int):
	selected = item if definitions.items.has(str(item)) else -1
	var sets:Array = definitions.items.get(str(selected),[])
	if not prepared.has(sets):
		network = Graph.new()
		outgoing = {}
		for index in sets:
			index_links(definitions.sets[int(index)])
		index_links(definitions.common)
		prepared[sets] = [network,outgoing]
	else:
		network = prepared[sets][0]
		outgoing = prepared[sets][1]

func find(item:int,start:int,goals:Array):
	prepare(item)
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
	if network==null:
		prepare(selected)
	var candidates:Array = outgoing.get(start,[])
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
