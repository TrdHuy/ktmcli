extends RefCounted

# NPC packet IDs are local to their type. Only scene-facing lookups use the offset.
const NPC_BASE := 0x7F000000
const MARKS := [0,11,12,67,68,56,57]

var residents := {}
var by_template := {}
var states := []
var revision := 0
var marks := {}
var retired := {}

var marked := 0

func select_npc(id:int):
	marked = NPC_BASE+id

func clear():
	marked = 0
	residents.clear()
	by_template.clear()
	states.clear()
	revision = 0
	marks.clear()
	retired.clear()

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

func sync(rows:Dictionary,tasks,changed:bool,current:=0) -> Array:
	if retired:
		retired.clear()
	var rebuild := (changed or rows.size()!=residents.size()) and not same_population(rows)
	var latest:Array = tasks if tasks is Array else []
	if not rebuild and revision==current and latest==states:
		return []
	revision = current
	if rebuild:
		if marked>=NPC_BASE and not is_same(rows.get(marked-NPC_BASE),residents.get(marked)):
			marked = 0
		# A removal and another spawn can reuse an ID before the scene ticks.
		# Retire the old instance even when it had no quest marker.
		for id in residents:
			if not is_same(rows.get(id-NPC_BASE),residents[id]):
				retired[id] = residents[id][2]
		residents.clear()
		by_template.clear()
		for row in rows.values():
			var id:int = NPC_BASE+row[1]
			residents[id] = row
			by_template.get_or_add(row[2],[]).append(id)
	# Single-state updates mutate one record in place. Snapshot only on a change.
	if states!=latest:
		states = latest.duplicate(true)
	var saved := {}
	for task in states:
		if not saved.has(task[1]):
			saved[task[1]] = task[2]
	var next := {}
	for id in residents:
		var npc:Dictionary = residents[id]
		var state:int = npc.get("scene_task",saved.get(npc[2],0))
		if state>0 and state<MARKS.size():
			next[id] = MARKS[state]
	var delta := []
	for id in marks:
		if retired.has(id) or marks[id]!=next.get(id):
			delta.append({1:id,3:marks[id],7:0})
	for id in next:
		if retired.has(id) or next[id]!=marks.get(id):
			delta.append({1:id,3:next[id],5:-1,7:1})
	marks = next
	return delta

func append_points(points:Dictionary):
	for id in residents:
		var npc:Dictionary = residents[id]
		points[id] = Vector2(npc[5],npc[6])

func release(group:Dictionary,id:int,auras:Dictionary,pending:Dictionary,last:Dictionary):
	if not group.has(id):
		return
	if marked==id:
		marked = 0
	if group[id].has("motion"):
		group[id].motion.cancel()
	group.erase(id)
	pending.erase(id)
	last.erase(id)
	for key in auras.keys():
		if key.x==id:
			auras.erase(key)
