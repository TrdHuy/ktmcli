extends RefCounted

static var scene_objects_core := KtmSceneObjects.new()

# Serialized scene order also decides a lookup when IDs collide across groups.
enum Kind { LEADER, PLAYER, MONSTER, NPC, STAND_IN, GATHER, AREA, PORTAL, DROP, BOT }
# ANY corresponds to the non-generic overload. The typed overload checks
# the first value in each group before scanning the remaining records.
enum Family { ANY, OBJECT, SPRITE, GOODS, TELEPORT }
const LIMIT := [1,5,5,5,5,0,0,0,1,5]
const PASSIVE := [Kind.GATHER,Kind.AREA,Kind.PORTAL]

# Dictionary slots survive removal. The most recently freed slot is reused
# first, while replacing the value of an existing key leaves its slot alone.
# ktmcore/scene: slot order, turns and family filters come from ktmcore
# state/scene_objects. The slot table here stays in step for id lookups.
class Slots:
	var ids := []
	var positions := {}
	var free_slots := []
	var bound := false
	var mirror := KtmSlots.new()

	func add(id:int):
		mirror.add(id)
		hold(id)

	func hold(id:int):
		if positions.has(id):
			return
		if free_slots:
			var slot:int = free_slots.pop_back()
			ids[slot] = id
			positions[id] = slot
		else:
			positions[id] = ids.size()
			ids.append(id)

	func remove(id:int):
		mirror.remove(id)
		release(id)

	func release(id:int):
		if positions.has(id):
			var slot:int = positions[id]
			positions.erase(id)
			ids[slot] = null
			free_slots.append(slot)

	func clear():
		mirror.clear()
		ids.clear()
		positions.clear()
		free_slots.clear()

	func sync(rows:Dictionary):
		# The owner can mutate a bound table between two snapshots.
		for id in positions.keys():
			if not rows.has(id):
				release(id)
		for id in rows:
			hold(id)

	func ordered(rows:Dictionary) -> Array:
		var changed := bound and not is_same(rows,positions)
		if changed:
			sync(rows)
		return mirror.ordered(rows.keys() if changed else [],changed)

# One cursor per enabled group. The ID snapshot survives a yield. Removing an
# entry skips its turn, replacing it resolves the new instance, and a new key
# only participates on the next pass.
class Cursor:
	var slots := Slots.new()
	var keys := []
	var index := 0
	var used := 0

	# A display queue already tracks live IDs. Reuse its slots without
	# taking ownership of, or copying, the complete actor dictionaries.
	func turn_ids(limit:int) -> Array:
		return slots.mirror.frame(limit)

	func advance(rows:Dictionary,limit:int,ids_only:=false) -> Array:
		var result := []
		if not keys:
			if not rows:
				return result
			keys = slots.ordered(rows)
			index = 0
		while index<keys.size():
			if used>limit:
				used = 0
				return result
			var id = keys[index]
			index += 1
			var row = rows.get(id)
			if row==null:
				rows.erase(id)
				slots.remove(id)
				continue
			result.append(id if ids_only else row)
			used += 1
		# The counter persists across passes, including frames with no objects.
		keys.clear()
		return result

var groups:Array[Dictionary] = []
var cursors:Array[Cursor] = []

func _init():
	for kind in LIMIT.size():
		groups.append({})
		cursors.append(Cursor.new())

func bind_sprites(players:Dictionary,monsters:Dictionary,npcs:Dictionary):
	groups[Kind.PLAYER] = players
	groups[Kind.MONSTER] = monsters
	groups[Kind.NPC] = npcs
	for kind in [Kind.PLAYER,Kind.MONSTER,Kind.NPC]:
		var slots := cursors[kind].slots
		slots.clear()
		slots.bound = true
		for id in groups[kind]:
			slots.add(id)

func add(kind:Kind,id:int,row:Dictionary):
	cursors[kind].slots.add(id)
	groups[kind][id] = row

func remove(kind:Kind,id:int):
	cursors[kind].slots.remove(id)
	groups[kind].erase(id)

func clear():
	for kind in groups.size():
		groups[kind].clear()
		cursors[kind].slots.clear()

func find(id:int,sprite_only:=false) -> Dictionary:
	for kind in groups.size():
		if groups[kind].has(id):
			# The type check is after lookup, not a filter on the search.
			if sprite_only and kind in [Kind.PORTAL,Kind.DROP]:
				return {}
			return groups[kind][id] if groups[kind][id]!=null else {}
	return {}

func entries(kind:=-1) -> Array:
	var result := []
	if kind < -1 or kind>=groups.size():
		return result
	for index in (range(groups.size()) if kind==-1 else [kind]):
		var rows := groups[index]
		for id in cursors[index].slots.ordered(rows):
			result.append(rows[id])
	return result

# Return a detached snapshot in registry order. Callers apply their local
# predicate with Array.filter or scan it directly for a minimum.
static func matches(kind:Kind,family:Family,rows:Dictionary,order:Variant=null,ids_only:=false) -> Array:
	var present := []
	var empty := []
	for id in (rows.keys() if order==null else order):
		if id!=null and rows.has(id):
			present.append(id)
			if rows[id]==null:
				empty.append(id)
	var found:Array = scene_objects_core.matches(kind,family,present,empty)
	return found if ids_only else found.map(func(id): return rows[id])

func find_objects(family:Family=Family.ANY) -> Array:
	var result := []
	for index in groups.size():
		var rows := groups[index]
		if rows:
			result.append_array(matches(index,family,rows,cursors[index].slots.ordered(rows)))
	return result

func frame(kind:Kind) -> Array:
	if kind in PASSIVE:
		return []
	return cursors[kind].advance(groups[kind],LIMIT[kind])
