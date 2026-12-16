extends RefCounted

# A present leader consumes the save frame. Process one other actor on each following frame.
const Index = preload("res://game/actors/sprite_index.gd")
const Registry = preload("res://game/actors/scene_objects.gd")
const Slots = Registry.Slots
const Kind = Registry.Kind
const PEER := 0
const MONSTER := 1
const NPC := 2
var waiting := [{},{},{}]
var order := []
var cursor := 0
var first := false

# A settings pass visits the two actor groups separately. Record joins
# and departures even between saves to preserve the order of free slots.
var peers := [Slots.new(),Slots.new()]
var monsters := Slots.new()
var npcs := Slots.new()
var gathering := Slots.new()

# Role packets precede the monster population snapshot in the host. Each
# cursor advances once, even when both phases need the same turn decisions.
var current:Variant
var bot_ids := []
var world_ready := false
var leader := Slots.new()
var turns := {}

func _init():
	for kind in [Kind.LEADER,Kind.PLAYER,Kind.MONSTER,Kind.NPC,Kind.BOT]:
		turns[kind] = Registry.Cursor.new()
	turns[Kind.LEADER].slots = leader
	turns[Kind.PLAYER].slots = peers[0]
	turns[Kind.MONSTER].slots = monsters
	turns[Kind.NPC].slots = npcs
	turns[Kind.BOT].slots = peers[1]
	for group in [peers[0],peers[1],monsters,npcs]:
		group.bound = true

# Keep ticking even with no queued text. Both the slot snapshot and
# counter survive yields independently of the settings save pass.
func begin_roles(local_id:int):
	if not leader.positions.has(local_id):
		leader.clear()
		if local_id>0:
			leader.add(local_id)
	current = {}
	world_ready = false
	for kind in [Kind.LEADER,Kind.PLAYER]:
		for id in turns[kind].turn_ids(Registry.LIMIT[kind]):
			current[id] = true
	bot_ids = turns[Kind.BOT].turn_ids(Registry.LIMIT[Kind.BOT])

func due(id:int) -> bool:
	# A detached preview has no server ID and no registered scene cursor.
	return id<=0 or current==null or current.has(id) or bot_ids.has(id)

func render_turns(local_id:int) -> Dictionary:
	if current==null:
		begin_roles(local_id)
	if not world_ready:
		for kind in [Kind.MONSTER,Kind.NPC]:
			for id in turns[kind].turn_ids(Registry.LIMIT[kind]):
				current[id+Index.NPC_BASE if kind==Kind.NPC else id] = true
		for id in bot_ids:
			current[id] = true
		bot_ids.clear()
		world_ready = true
	return current

func end_frame():
	current = null
	bot_ids.clear()
	world_ready = false

func sync_npcs(residents:Dictionary,retired:Dictionary):
	if not retired and npcs.positions.size()==residents.size():
		return
	for id in retired:
		npcs.remove(id-Index.NPC_BASE)
	for id in residents:
		npcs.add(id)

func fall(id:int,active:Dictionary,fallen:Dictionary):
	var held:Dictionary = waiting[MONSTER].get(id,{})
	if held and is_same(held.actor,active):
		held.actor = fallen

func join_peer(id:int,bot:bool):
	peers[int(bot)].add(id)

func leave_peer(id:int):
	for group in peers:
		group.remove(id)

func reset():
	end_frame()
	leader.clear()
	monsters.clear()
	npcs.clear()
	gathering.clear()
	for group in peers:
		group.clear()
	finish()

func finish():
	for group in waiting:
		group.clear()
	order.clear()
	cursor = 0
	first = false

func start(previous:Array,players:Dictionary,bots:Dictionary,active:Dictionary,residents:Dictionary,has_leader:=true,fallen:Dictionary={}):
	# A second save cancels the old pass. Actors still waiting have not seen
	# the previous save yet, so preserve their individual visible settings.
	var pending := waiting
	waiting = [{},{},{}]
	order.clear()
	cursor = 0
	first = has_leader
	var rows := [{},{}]
	for id in players:
		rows[int(Index.is_bot(id,players[id],bots))][id] = players[id]
	for i in peers.size():
		# The bot header can arrive later than the spawn record.
		for id in peers[i].ordered(rows[i]):
			add(PEER,id,players[id],previous,pending)
	var actors := active.merged(fallen) if fallen else active
	for id in monsters.ordered(actors):
		add(MONSTER,id,actors[id],previous,pending)
	for id in npcs.ordered(residents):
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
			finish()

func settings(group:int,id:int,actor:Dictionary,current:Array) -> Array:
	var held:Dictionary = waiting[group].get(id,{})
	return held.values if held and is_same(held.actor,actor) else current
