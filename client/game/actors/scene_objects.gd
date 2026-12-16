extends RefCounted

# Serialized scene order also decides a lookup when IDs collide across groups.
enum Kind { LEADER, PLAYER, MONSTER, NPC, STAND_IN, GATHER, AREA, PORTAL, DROP, BOT }
const LIMIT := [1,5,5,5,5,0,0,0,1,5]
const PASSIVE := [Kind.GATHER,Kind.AREA,Kind.PORTAL]

# One cursor per enabled group. The ID snapshot survives a yield. Removing an
# entry skips its turn, replacing it resolves the new instance, and a new key
# only participates on the next pass.
class Cursor:
	var keys := []
	var index := 0
	var used := 0

	func advance(rows:Dictionary,limit:int) -> Array:
		var result := []
		if not keys:
			if not rows:
				return result
			keys = rows.keys()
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
				continue
			result.append(row)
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

func add(kind:Kind,id:int,row:Dictionary):
	groups[kind][id] = row

func remove(kind:Kind,id:int):
	groups[kind].erase(id)

func clear():
	for rows in groups:
		rows.clear()

func find(id:int,sprite_only:=false) -> Dictionary:
	for kind in groups.size():
		if groups[kind].has(id):
			# The type check is after lookup, not a filter on the search.
			if sprite_only and kind in [Kind.PORTAL,Kind.DROP]:
				return {}
			return groups[kind][id]
	return {}

func entries(kind:=-1) -> Array:
	if kind!=-1:
		return groups[kind].values() if kind>=0 and kind<groups.size() else []
	var result := []
	for rows in groups:
		result.append_array(rows.values())
	return result

func frame(kind:Kind) -> Array:
	if kind in PASSIVE:
		return []
	return cursors[kind].advance(groups[kind],LIMIT[kind])
