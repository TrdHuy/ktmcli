extends RefCounted

# Serialized scene order also decides a lookup when IDs collide across groups.
enum Kind { LEADER, PLAYER, MONSTER, NPC, STAND_IN, GATHER, AREA, PORTAL, DROP, BOT }
# ANY corresponds to the non-generic overload. The typed overload checks
# the first value in each group before scanning the remaining records.
enum Family { ANY, OBJECT, SPRITE, GOODS, TELEPORT }
const LIMIT := [1,5,5,5,5,0,0,0,1,5]
const PASSIVE := [Kind.GATHER,Kind.AREA,Kind.PORTAL]

# Dictionary slots survive removal. The most recently freed slot is reused
# first, while replacing the value of an existing key leaves its slot alone.
class Slots:
	var ids := []
	var positions := {}
	var free_slots := []
	var bound := false

	func add(id:int):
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
		if positions.has(id):
			var slot:int = positions[id]
			positions.erase(id)
			ids[slot] = null
			free_slots.append(slot)

	func clear():
		ids.clear()
		positions.clear()
		free_slots.clear()

	func sync(rows:Dictionary):
		# The owner can mutate a bound table between two snapshots.
		for id in positions.keys():
			if not rows.has(id):
				remove(id)
		for id in rows:
			add(id)

	func ordered(rows:Dictionary) -> Array:
		if bound and not is_same(rows,positions):
			sync(rows)
		return ids.filter(func(id):return id!=null) if free_slots else ids.duplicate()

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
		return advance(slots.positions,limit,true)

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
	if rows.is_empty() or (family==Family.GOODS and kind!=Kind.DROP) or (family==Family.TELEPORT and kind!=Kind.PORTAL):
		return []
	if family==Family.SPRITE and kind in [Kind.DROP,Kind.PORTAL]:
		return []
	var result := []
	for id in (rows.keys() if order==null else order):
		if id==null or not rows.has(id):
			continue
		var row = rows[id]
		if row==null:
			if family!=Family.ANY and result.is_empty():
				return []
			continue
		result.append(id if ids_only else row)
	return result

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
