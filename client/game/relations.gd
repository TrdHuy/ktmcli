extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

enum Mode { PEACE, TEAM, GUILD, ALL, MORAL, CUSTOM, SERVER }
const KINDS := ["","enemy","danger"]
const CAPACITY := 10
const MAX_ENEMIES := 4
var slots := []
var labels := {}
var target := 0
# ktmcore/scene: relations, slots and enemy choice come from ktmcore
# state/relations. Entries, names and factions are built here.
var mirror := Core.create("scene",&"KtmNearby")

static func faction_match(a:Dictionary,b:Dictionary,key:int) -> bool:
	return a.get(key,0)>0 and a[key]==b.get(key,0)

# Outside the player roster allegiance comes from the sprite's camp.
# Dynamic NPCs use monster data but never participate in combat.
static func camp_enemy(own:int,other:int,monster_type:=-1) -> bool:
	return Core.route("scene",&"KtmRelations","camp enemy",func(core): return core.camp_enemy(own,other,monster_type),
		script_camp_enemy.bind(own,other,monster_type))

static func script_camp_enemy(own:int,other:int,monster_type:=-1) -> bool:
	return other!=-1 and other!=own and monster_type!=10

static func classify(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> String:
	return Core.route("scene",&"KtmRelations","relation kind",func(core):
		return KINDS[core.relation(me,peer,allowed,challenged,teammate)[0]],
		script_classify.bind(me,peer,allowed,challenged,teammate))

static func script_classify(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> String:
	if not allowed:
		return ""
	if challenged:
		return "enemy"
	var mine:int = me.get(10,0)
	var other:int = peer.get(10,0)
	if mine==Mode.CUSTOM and other==Mode.CUSTOM:
		return "danger" if me.get(51,-1)!=-1 and script_camp_enemy(me[51],peer.get(51,-1)) else ""
	if teammate or faction_match(me,peer,6) or faction_match(me,peer,8):
		return ""
	var foreign:bool = me.get(37,0)!=peer.get(37,0)
	if other==Mode.ALL or (other==Mode.SERVER and foreign):
		return "danger"
	if mine in [Mode.TEAM,Mode.GUILD] and other in [Mode.TEAM,Mode.GUILD]:
		return "danger"
	if other==Mode.MORAL and me.get(11,0)>0:
		return "danger"
	if mine==Mode.ALL:
		return "enemy"
	if mine==Mode.SERVER or other==Mode.SERVER:
		return "enemy" if foreign else ""
	return "enemy" if mine==Mode.MORAL and peer.get(11,0)>0 else ""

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

# Unity updates the role record at each integer movement step. Only use
# the current actor if it still belongs to that exact roster entry.
static func role_position(peer:Dictionary,actor:Dictionary) -> Vector2:
	if is_same(actor.get("role_record"),peer):
		return Vector2(Vector2i(actor.point))
	return Vector2(peer[13],peer[14])

# [id, record point, actor point or null, same record, kind, enemy]
static func peer_row(id:int,peer:Dictionary,actor,kind:int,hostile:bool) -> Array:
	var point = Vector2(Vector2i(actor.point)) if actor else null
	return [id,Vector2(peer[13],peer[14]),point,actor!=null and is_same(actor.get("role_record"),peer),kind,hostile]

func nearby(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary) -> Array:
	if not mirror:
		return script_nearby(data,hero,players,allowed,factions)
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
	if Core.mode("scene")!="native":
		var original := script_nearby(data,hero,players,allowed,factions)
		Core.check("scene","nearby slots",placed.map(func(label): return [label[0],KINDS[label[1]],label[2]]),
			original.map(func(entry): return [entry.id,entry.kind,entry.slot]))
		return original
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

func script_nearby(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary) -> Array:
	var peers:Dictionary = data.nearby
	if slots.is_empty():
		slots.resize(CAPACITY)
		labels.clear()
	# A freed slot is filled before later slots, which stay in place. The
	# distance test applies only to old entries, not to incoming roles.
	for i in slots.size():
		var id = slots[i]
		if id==null:
			continue
		if not peers.has(id) or role_position(peers[id],players.get(id,{})).distance_to(hero)>1500:
			labels.erase(id)
			slots[i] = null
	for id in peers.keys().slice(0,CAPACITY):
		if id in slots:
			continue
		var empty := slots.find(null)
		if empty<0:
			break
		var challenged:bool = id==data.duel_id or data.hostile.has(id)
		var entry := describe(peers[id],factions)
		entry.kind = classify(data.relation,peers[id],allowed,challenged,data.members.has(id)) if players.has(id) else ""
		entry.slot = empty
		slots[empty] = id
		labels[id] = entry
	var entries := []
	for id in slots:
		if id!=null:
			entries.append(labels[id])
	return entries

func closest(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary) -> Array:
	return Core.route("scene",&"KtmRelations","closest enemies",func(core):
		var rows := []
		for id in data.nearby:
			if players.has(id):
				var challenged:bool = id==data.duel_id or data.hostile.has(id)
				var relation:Array = core.relation(data.relation,data.nearby[id],allowed,challenged,data.members.has(id))
				rows.append(peer_row(id,data.nearby[id],players[id],0,relation[1]))
		var found := []
		for rival in core.closest(hero,rows):
			var entry := describe(data.nearby[rival[0]],factions)
			entry.distance = rival[1]
			found.append(entry)
		return found,
		script_closest.bind(data,hero,players,allowed,factions))

func script_closest(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary) -> Array:
	var found := []
	for id in data.nearby:
		if not players.has(id):
			continue
		var peer:Dictionary = data.nearby[id]
		var challenged:bool = id==data.duel_id or data.hostile.has(id)
		if not script_enemy(data.relation,peer,allowed,challenged,data.members.has(id)):
			continue
		# Insert after equal distances to keep the original server order.
		var distance := role_position(peer,players[id]).distance_to(hero)
		var index := 0
		while index<found.size() and found[index].distance<=distance:
			index += 1
		if index>=MAX_ENEMIES:
			continue
		var entry := describe(peer,factions)
		entry.distance = distance
		found.insert(index,entry)
		if found.size()>MAX_ENEMIES:
			found.pop_back()
	return found

static func enemy(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> bool:
	return Core.route("scene",&"KtmRelations","relation enemy",func(core):
		return core.relation(me,peer,allowed,challenged,teammate)[1],
		script_enemy.bind(me,peer,allowed,challenged,teammate))

static func script_enemy(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> bool:
	if not allowed:
		return false
	if challenged:
		return true
	var mine:int = me.get(10,0)
	var other:int = peer.get(10,0)
	if mine==Mode.CUSTOM and other==Mode.CUSTOM:
		return me.get(51,-1)!=-1 and script_camp_enemy(me[51],peer.get(51,-1))
	if teammate or faction_match(me,peer,6) or faction_match(me,peer,8):
		return false
	if mine==Mode.ALL or other==Mode.ALL:
		return true
	if mine==Mode.SERVER or other==Mode.SERVER:
		return me.get(37,0)!=peer.get(37,0)
	if mine in [Mode.TEAM,Mode.GUILD] and other in [Mode.TEAM,Mode.GUILD]:
		return true
	return (mine==Mode.MORAL and peer.get(11,0)>0) or (other==Mode.MORAL and me.get(11,0)>0)

static func attackable(data:Dictionary,id:int,allowed:bool) -> bool:
	return Core.route("scene",&"KtmRelations","relation attackable",func(core):
		if not data.get("nearby",{}).has(id):
			return false
		var challenged:bool = id==data.get("duel_id",-1) or data.get("hostile",{}).has(id)
		return core.relation(data.get("relation",{}),data.nearby[id],allowed,challenged,data.get("members",{}).has(id))[2],
		script_attackable.bind(data,id,allowed))

static func script_attackable(data:Dictionary,id:int,allowed:bool) -> bool:
	if not allowed or not data.get("nearby",{}).has(id):
		return false
	var challenged:bool = id==data.get("duel_id",-1) or data.get("hostile",{}).has(id)
	var me:Dictionary = data.get("relation",{})
	return (challenged or me.get(10,0)!=Mode.PEACE) and script_enemy(
		me,data.nearby[id],allowed,challenged,data.get("members",{}).has(id))

static func alive(data:Dictionary,id:int,unit:Dictionary) -> bool:
	return Core.route("scene",&"KtmRelations","alive",func(core):
		return core.alive(unit.get("dead",false),unit.hp,data.get("nearby",{}).get(id,{}).get(16)),
		script_alive.bind(data,id,unit))

static func script_alive(data:Dictionary,id:int,unit:Dictionary) -> bool:
	return not unit.get("dead",false) and unit.hp>0 and data.get("nearby",{}).get(id,{}).get(16,unit.hp)>0

# [id, point, nearby, alive, attackable]
static func player_rows(core:RefCounted,data:Dictionary,players:Dictionary,allowed:bool) -> Array:
	var rows := []
	var listed:Dictionary = data.get("nearby",{})
	for id in players:
		var unit:Dictionary = players[id]
		var attack := false
		if listed.has(id):
			var challenged:bool = id==data.get("duel_id",-1) or data.get("hostile",{}).has(id)
			attack = core.relation(data.get("relation",{}),listed[id],allowed,challenged,data.get("members",{}).has(id))[2]
		rows.append([id,unit.point,listed.has(id),core.alive(unit.get("dead",false),unit.hp,listed.get(id,{}).get(16)),attack])
	return rows

static func found(pick:Array) -> Dictionary:
	return {"id":pick[0],"point":pick[1]} if pick else {}

static func nearest_enemy(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool) -> Dictionary:
	return Core.route("scene",&"KtmRelations","nearest enemy",func(core):
		return found(core.nearest_enemy(hero,player_rows(core,data,players,allowed),allowed)),
		script_nearest_enemy.bind(data,players,hero,allowed))

static func script_nearest_enemy(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool) -> Dictionary:
	if not allowed:
		return {}
	var nearest := {}
	var distance := 800.0
	for id in players:
		var unit:Dictionary = players[id]
		if not script_alive(data,id,unit) or not script_attackable(data,id,allowed):
			continue
		var gap := hero.distance_to(unit.point)
		if gap<=distance and (not nearest or int(gap-distance)<0):
			distance = gap
			nearest = {"id":id,"point":unit.point}
	return nearest

func candidate(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,training:bool,revive:bool) -> Dictionary:
	return Core.route("scene",&"KtmRelations","candidate",func(core):
		return found(core.candidate(hero,player_rows(core,data,players,allowed),target,allowed,training,revive)),
		script_candidate.bind(data,players,hero,allowed,training,revive))

func script_candidate(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,training:bool,revive:bool) -> Dictionary:
	if not training and not revive:
		var rival := script_nearest_enemy(data,players,hero,allowed)
		if rival:
			return rival
	if not players.has(target) or not data.nearby.has(target):
		return {}
	var unit:Dictionary = players[target]
	if script_alive(data,target,unit)==revive or script_attackable(data,target,allowed)==revive:
		return {}
	return {"id":target,"point":unit.point}
