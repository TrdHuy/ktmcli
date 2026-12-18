extends RefCounted

var definitions:Dictionary
var network:RefCounted
var prepared := {}
var selected := -1
var current = null

var core:RefCounted

func _init(data:Dictionary):
	definitions = data
	core = KtmTravel.new()
	if not core.configure(data):
		core = null
		push_error("KTM_TRAVEL invalid links")

func prepare(item:int):
	var choice:int = core.prepare(item)
	selected = choice

func find(item:int,start:int,goals:Array):
	prepare(item)
	var native_path = null
	native_path = core.route(start,goals)
	current = native_path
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
	return core.action(link,point)

func retry_action(now:float,deadline:float,retried:bool) -> int:
	return core.wait_action(now,deadline,retried)

func edge(start:int,goal:int,point:Vector2) -> Array:
	var native_edge:Array = []
	native_edge = core.edge(start,goal,point)
	return native_edge
