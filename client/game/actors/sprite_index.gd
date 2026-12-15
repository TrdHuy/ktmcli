extends RefCounted

# NPC packet IDs are local to their type. Only scene-facing lookups use the offset.
const NPC_BASE := 0x7F000000
const MARKS := [0,11,12,67,68,56,57]

var residents := {}
var by_template := {}
var states := []
var marks := {}

var selected_npc := 0

func select_npc(id:int):
	selected_npc = NPC_BASE+id

func selection(player:int,monster:int) -> int:
	if player>0 or monster>0:
		selected_npc = 0
		return player if player>0 else monster
	return selected_npc

func clear():
	selected_npc = 0
	residents.clear()
	by_template.clear()
	states.clear()
	marks.clear()

func find(id:int,players:Dictionary,creatures:Dictionary) -> Dictionary:
	if players.has(id):
		return players[id]
	if creatures.has(id):
		return creatures[id]
	return residents.get(id,{})

func by_resource(code:int) -> Array:
	return by_template.get(code,[])

func same_population(rows:Dictionary) -> bool:
	if rows.size()!=residents.size():
		return false
	for id in rows:
		if not is_same(rows[id],residents.get(NPC_BASE+id)):
			return false
	return true

func sync(rows:Dictionary,tasks,changed:bool) -> Array:
	var rebuild := (changed or rows.size()!=residents.size()) and not same_population(rows)
	var latest:Array = tasks if tasks is Array else []
	if not rebuild and latest==states:
		return []
	var replaced := {}
	if rebuild:
		if selected_npc and not is_same(rows.get(selected_npc-NPC_BASE),residents.get(selected_npc)):
			selected_npc = 0
		for id in marks:
			if not is_same(rows.get(id-NPC_BASE),residents.get(id)):
				replaced[id] = true
		residents.clear()
		by_template.clear()
		for row in rows.values():
			var id:int = NPC_BASE+row[1]
			residents[id] = row
			by_template.get_or_add(row[2],[]).append(id)
	# Single-state updates mutate one record in place. Snapshot only on a change.
	if states!=latest:
		states = latest.duplicate(true)
	var seen := {}
	var next := {}
	for task in states:
		var code:int = task[1]
		if seen.has(code):
			continue
		seen[code] = true
		var state:int = task[2]
		if state>0 and state<MARKS.size():
			for id in by_resource(code):
				next[id] = MARKS[state]
	var delta := []
	for id in marks:
		if replaced.has(id) or marks[id]!=next.get(id):
			delta.append({1:id,3:marks[id],7:0})
	for id in next:
		if replaced.has(id) or next[id]!=marks.get(id):
			delta.append({1:id,3:next[id],5:-1,7:1})
	marks = next
	return delta

func append_points(points:Dictionary):
	for id in residents:
		var npc:Dictionary = residents[id]
		points[id] = Vector2(npc[5],npc[6])

static func release(group:Dictionary,id:int,auras:Dictionary,pending:Dictionary,last:Dictionary):
	if not group.has(id):
		return
	if group[id].has("motion"):
		group[id].motion.cancel()
	group.erase(id)
	pending.erase(id)
	last.erase(id)
	for key in auras.keys():
		if key.x==id:
			auras.erase(key)
