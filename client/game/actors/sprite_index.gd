extends RefCounted

# NPC packet IDs are local to their type. Only scene-facing lookups use the offset.
enum Base {
	PLAYER = 0, NPC = 0x7F000000, MONSTER = 0x7F010000, GATHER = 0x7F400000,
	AREA = 0x7F410000, DROP = 0x7F420000, STAND_IN = 0x7F430000,
	PORTAL = 0x7F440000, BOT = 0x7F450000, LIMIT = 0x7F500000,
}
const NPC_BASE := Base.NPC
const MARKS := [0,11,12,67,68,56,57]

var residents := {}
var fields := {}
var by_template := {}
var states := []
var revision := 0
var marks := {}
var deferred_marks := false
var retired := {}

var marked := 0

func select_npc(id:int):
	marked = NPC_BASE+id

func clear():
	marked = 0
	residents.clear()
	fields.clear()
	by_template.clear()
	states.clear()
	revision = 0
	marks.clear()
	deferred_marks = false
	retired.clear()

# The visible player table contains both roles and bots. Only the same
# spawn record belongs to the bot group when a numeric ID is reused.
static func is_bot(id:int,player:Dictionary,bots:Dictionary) -> bool:
	return bots.has(id) and is_same(player.get("role_record"),bots[id])

func refresh_fields(snapshot:Dictionary):
	if not snapshot.has("units"):
		return
	fields.clear()
	for row in snapshot.units:
		if row.size()>7 and row[7] is Array and row[7].size()>3 and row[7][3] in ["gather","zone"]:
			# Keep the scene ID for opacity lookup, never the raw collection ID.
			fields[row[0]] = {1:row[0],5:row[3],6:row[4]}

func find(id:int,players:Dictionary,creatures:Dictionary,bots:Dictionary={}) -> Dictionary:
	var player:Dictionary = players.get(id,{})
	if player and not is_bot(id,player,bots):
		return player
	if creatures.has(id):
		return creatures[id]
	if residents.has(id):
		return residents[id]
	return fields.get(id,player)

func by_resource(code:int) -> Array:
	return by_template.get(code,[])

func same_population(rows:Dictionary) -> bool:
	if rows.size()!=residents.size():
		return false
	for id in rows:
		if not is_same(rows[id],residents.get(NPC_BASE+id)):
			return false
	return true

func sync(rows:Dictionary,tasks,changed:bool,current:=0,allow_new_marks:=true) -> Array:
	if retired:
		retired.clear()
	var rebuild := (changed or rows.size()!=residents.size()) and not same_population(rows)
	var latest:Array = tasks if tasks is Array else []
	if not rebuild and revision==current and latest==states and not (deferred_marks and allow_new_marks):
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
	deferred_marks = false
	var next := {}
	for id in residents:
		var npc:Dictionary = residents[id]
		var state:int = npc.get("scene_task",saved.get(npc[2],0))
		if state>0 and state<MARKS.size():
			# A slow frame can remove stale marks, but cannot start new auras.
			# Re-evaluate the latest state once rendering recovers.
			if allow_new_marks or (not retired.has(id) and marks.get(id)==MARKS[state]):
				next[id] = MARKS[state]
			else:
				deferred_marks = true
	var delta := []
	for id in marks:
		if retired.has(id) or marks[id]!=next.get(id):
			delta.append({1:id,3:marks[id],7:0})
	for id in next:
		if retired.has(id) or next[id]!=marks.get(id):
			delta.append({1:id,3:next[id],5:-1,7:1})
	marks = next
	return delta

# Resolve lookups in the configured render order. Existing entries are
# leaders, followed by peers, monsters, NPCs, field objects and finally bots.
func append_points(points:Dictionary,players:Dictionary,creatures:Dictionary,bots:Dictionary):
	for id in players:
		if is_bot(id,players[id],bots) and (creatures.has(id) or residents.has(id) or fields.has(id)):
			continue
		points.get_or_add(id,players[id].point)
	for id in creatures:
		points.get_or_add(id,creatures[id].point)
	for group in [residents,fields]:
		for id in group:
			var row:Dictionary = group[id]
			points.get_or_add(id,Vector2(row[5],row[6]))

func release(group:Dictionary,id:int,auras:Dictionary,hits):
	if not group.has(id):
		return
	if marked==id:
		marked = 0
	if group[id].has("motion"):
		group[id].motion.cancel()
	group.erase(id)
	hits.forget(id)
	for key in auras.keys():
		if key.x==id:
			auras.erase(key)

func retire_effects(auras:Dictionary,hits,actions:Dictionary):
	for id in retired:
		hits.forget(id)
		actions.erase(id)
	for key in auras.keys():
		if retired.has(key.x):
			auras.erase(key)
