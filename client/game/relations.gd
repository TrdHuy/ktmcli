extends RefCounted

static var relations_core := KtmRelations.new()

enum Mode { PEACE, TEAM, GUILD, ALL, MORAL, CUSTOM, SERVER }
const KINDS := ["","enemy","danger"]
const CAPACITY := 10
var slots := []
var labels := {}
var target := 0
# ktmcore/scene: relations, slots and enemy choice come from ktmcore
# state/relations. Entries, names and factions are built here.
var mirror := KtmNearby.new()

# Outside the player roster allegiance comes from the sprite's camp.
# Dynamic NPCs use monster data but never participate in combat.
static func camp_enemy(own:int,other:int,monster_type:=-1) -> bool:
	return relations_core.camp_enemy(own,other,monster_type)

static func classify(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> String:
	return KINDS[relations_core.relation(me,peer,allowed,challenged,teammate)[0]]

static func describe(row:Dictionary,factions:Dictionary) -> Dictionary:
	var faction:Dictionary = factions.get(str(row.get(4,0)),{})
	return {"id":row[1],"name":row[2],"level":row.get(5,0),"school":faction.get("Name",""),
		"element":int(faction.get("Elemental",0)),"hp":row.get(16,0),"maximum":row.get(17,0),"picture":row.get(24,0)}

func refresh(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary,show_enemies:bool,
		scan_near:=true,scan_enemies:=true) -> Dictionary:
	hero = Vector2(Vector2i(hero))
	var result := {}
	if scan_near:
		result.near = nearby(data,hero,players,allowed,factions)
	if scan_enemies:
		result.enemies = closest(data,hero,players,allowed,factions) if show_enemies else []
	return result

# [id, record point, actor point or null, same record, kind, enemy]
static func peer_row(id:int,peer:Dictionary,actor,kind:int,hostile:bool) -> Array:
	var point = Vector2(Vector2i(actor.point)) if actor else null
	return [id,Vector2(peer[13],peer[14]),point,actor!=null and is_same(actor.get("role_record"),peer),kind,hostile]

func nearby(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary) -> Array:
	if slots.is_empty():
		mirror.clear()
	var peers:Dictionary = data.nearby
	var rows := []
	for id in peers:
		var kind := 0
		# Only the first ten listed players can receive a label.
		if rows.size()<CAPACITY and players.has(id):
			var challenged:bool = id==data.duel_id or data.hostile.has(id)
			kind = KINDS.find(classify(data.relation,peers[id],allowed,challenged,data.members.has(id)))
		rows.append(peer_row(id,peers[id],players.get(id),kind,false))
	var placed:Array = mirror.refresh(hero,rows)
	slots.clear()
	slots.resize(CAPACITY)
	var entries := []
	var kept := {}
	for label in placed:
		var id:int = label[0]
		var entry:Dictionary = labels.get(id,{})
		if label[3] or entry.is_empty():
			entry = describe(peers[id],factions)
			entry.kind = KINDS[label[1]]
			entry.slot = label[2]
		slots[label[2]] = id
		kept[id] = entry
		entries.append(entry)
	labels = kept
	return entries

func closest(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary) -> Array:
	var rows := []
	for id in data.nearby:
		if players.has(id):
			var challenged:bool = id==data.duel_id or data.hostile.has(id)
			var relation:Array = relations_core.relation(data.relation,data.nearby[id],allowed,challenged,data.members.has(id))
			rows.append(peer_row(id,data.nearby[id],players[id],0,relation[1]))
	var found := []
	for rival in relations_core.closest(hero,rows):
		var entry := describe(data.nearby[rival[0]],factions)
		entry.distance = rival[1]
		found.append(entry)
	return found

static func enemy(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> bool:
	return relations_core.relation(me,peer,allowed,challenged,teammate)[1]

static func attackable(data:Dictionary,id:int,allowed:bool) -> bool:
	if not data.get("nearby",{}).has(id):
		return false
	var challenged:bool = id==data.get("duel_id",-1) or data.get("hostile",{}).has(id)
	return relations_core.relation(data.get("relation",{}),data.nearby[id],allowed,challenged,data.get("members",{}).has(id))[2]

static func alive(data:Dictionary,id:int,unit:Dictionary) -> bool:
	return relations_core.alive(unit.get("dead",false),unit.hp,data.get("nearby",{}).get(id,{}).get(16))

# [id, point, nearby, alive, attackable]
static func player_rows(data:Dictionary,players:Dictionary,allowed:bool) -> Array:
	var rows := []
	var listed:Dictionary = data.get("nearby",{})
	for id in players:
		var unit:Dictionary = players[id]
		var attack := false
		if listed.has(id):
			var challenged:bool = id==data.get("duel_id",-1) or data.get("hostile",{}).has(id)
			attack = relations_core.relation(data.get("relation",{}),listed[id],allowed,challenged,data.get("members",{}).has(id))[2]
		rows.append([id,unit.point,listed.has(id),relations_core.alive(unit.get("dead",false),unit.hp,listed.get(id,{}).get(16)),attack])
	return rows

static func found(pick:Array) -> Dictionary:
	return {"id":pick[0],"point":pick[1]} if pick else {}

static func nearest_enemy(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool) -> Dictionary:
	return found(relations_core.nearest_enemy(hero,player_rows(data,players,allowed),allowed))

func candidate(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,training:bool,revive:bool) -> Dictionary:
	return found(relations_core.candidate(hero,player_rows(data,players,allowed),target,allowed,training,revive))
