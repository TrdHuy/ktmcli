extends RefCounted

const Graph = preload("res://game/world/graph.gd")
var definitions:Dictionary
var network:RefCounted
var prepared := {}
var outgoing := {}
var selected := -1
var current = null

var mode := str(ProjectSettings.get_setting("ktmcore/travel","script"))
var core:RefCounted
var mismatches := 0

func _init(data:Dictionary):
	definitions = data
	if mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmTravel"):
			core = ClassDB.instantiate(&"KtmTravel") as RefCounted
		if not core:
			push_error("KTM_TRAVEL missing extension")
		elif not core.configure(data):
			core = null
			push_error("KTM_TRAVEL invalid links")

func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_TRAVEL mismatch "+operation)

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
	if core:
		var choice:int = core.prepare(item)
		if mode=="native":
			selected = choice
			return
		compare("item",choice,item if definitions.items.has(str(item)) else -1)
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
	var native_path = null
	if core:
		native_path = core.route(start,goals)
		if mode=="native":
			current = native_path
			return current
	var route:Array = network.path(start,goals)
	current = null if route.is_empty() else route
	if core:
		compare("route",native_path,current)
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

func next_action(link:Array,point:Vector2) -> int:
	if core:
		var result:int = core.action(link,point)
		if mode=="native":
			return result
		compare("action",result,action(link,point))
	return action(link,point)

func retry_action(now:float,deadline:float,retried:bool) -> int:
	if core:
		var result:int = core.wait_action(now,deadline,retried)
		if mode=="native":
			return result
		compare("retry",result,wait_action(now,deadline,retried))
	return wait_action(now,deadline,retried)

func edge(start:int,goal:int,point:Vector2) -> Array:
	var native_edge:Array = []
	if core:
		native_edge = core.edge(start,goal,point)
		if mode=="native":
			return native_edge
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
	if core:
		compare("edge",native_edge,best)
	return best
