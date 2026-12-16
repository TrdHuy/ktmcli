extends RefCounted

# A present leader consumes the save frame. Process one other actor on each following frame.
const Index = preload("res://game/actors/sprite_index.gd")
const PEER := 0
const MONSTER := 1
const NPC := 2
var waiting := [{},{},{}]
var order := []
var cursor := 0
var first := false

func reset():
	for group in waiting:
		group.clear()
	order.clear()
	cursor = 0
	first = false

func start(previous:Array,players:Dictionary,bots:Dictionary,monsters:Dictionary,residents:Dictionary,has_leader:=true):
	# A second save cancels the old pass. Actors still waiting have not seen
	# the previous save yet, so preserve their individual visible settings.
	var pending := waiting
	waiting = [{},{},{}]
	order.clear()
	cursor = 0
	first = has_leader
	for bot in [false,true]:
		for id in players:
			if Index.is_bot(id,players[id],bots)==bot:
				add(PEER,id,players[id],previous,pending)
	for id in monsters:
		add(MONSTER,id,monsters[id],previous,pending)
	for id in residents:
		add(NPC,id,residents[id],previous,pending)

func add(group:int,id:int,actor:Dictionary,previous:Array,pending:Array):
	var last:Dictionary = pending[group].get(id,{})
	if last.is_empty() or not is_same(last.actor,actor):
		last = {"actor":actor,"values":previous}
	waiting[group][id] = last
	order.append(Vector2i(group,id))

func advance():
	if first:
		first = false
	elif cursor<order.size():
		var slot:Vector2i = order[cursor]
		waiting[slot.x].erase(slot.y)
		cursor += 1
		if cursor==order.size():
			reset()

func settings(group:int,id:int,actor:Dictionary,current:Array) -> Array:
	var held:Dictionary = waiting[group].get(id,{})
	return held.values if held and is_same(held.actor,actor) else current
