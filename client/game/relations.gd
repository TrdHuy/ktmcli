extends RefCounted

enum Mode { PEACE, TEAM, GUILD, ALL, MORAL, CUSTOM, SERVER }
const CAPACITY := 10
const MAX_ENEMIES := 4
var slots := []
var target := 0

static func faction_match(a:Dictionary,b:Dictionary,key:int) -> bool:
	return a.get(key,0)>0 and a[key]==b.get(key,0)

static func classify(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> String:
	if not allowed:
		return ""
	if challenged:
		return "enemy"
	var mine:int = me.get(10,0)
	var other:int = peer.get(10,0)
	if mine==Mode.CUSTOM and other==Mode.CUSTOM:
		return "danger" if me.get(51,-1)!=-1 and peer.get(51,-1)!=-1 and me[51]!=peer[51] else ""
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
		"hp":row.get(16,0),"maximum":row.get(17,0),"picture":row.get(24,0)}

func refresh(data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,factions:Dictionary,show_enemies:bool) -> Dictionary:
	var near := []
	var enemies := []
	var peers:Dictionary = data.nearby
	# Unity vacates old slots before filling from the first ten server entries.
	slots = slots.filter(func(id):
		return peers.has(id) and Vector2(peers[id][13],peers[id][14]).distance_to(hero)<=1500)
	for id in peers.keys().slice(0,CAPACITY):
		if id not in slots and slots.size()<CAPACITY:
			slots.append(id)
	for id in peers:
		var present := players.has(id)
		if id not in slots and not (show_enemies and present):
			continue
		var challenged:bool = id==data.duel_id or data.hostile.has(id)
		var entry := describe(peers[id],factions)
		entry.kind = classify(data.relation,peers[id],allowed,challenged,data.members.has(id)) if present else ""
		if id in slots:
			near.append(entry)
		if show_enemies and present and enemy(data.relation,peers[id],allowed,challenged,data.members.has(id)):
			entry.distance = hero.distance_squared_to(players[id].point)
			enemies.append(entry)
	enemies.sort_custom(func(a,b):return a.distance<b.distance)
	return {"near":near,"enemies":enemies.slice(0,MAX_ENEMIES)}

static func enemy(me:Dictionary,peer:Dictionary,allowed:bool,challenged:bool,teammate:bool) -> bool:
	if not allowed:
		return false
	if challenged:
		return true
	var mine:int = me.get(10,0)
	var other:int = peer.get(10,0)
	if mine==Mode.CUSTOM and other==Mode.CUSTOM:
		return me.get(51,-1)!=-1 and peer.get(51,-1)!=-1 and me[51]!=peer[51]
	if teammate or faction_match(me,peer,6) or faction_match(me,peer,8):
		return false
	if mine==Mode.ALL or other==Mode.ALL:
		return true
	if mine==Mode.SERVER or other==Mode.SERVER:
		return me.get(37,0)!=peer.get(37,0)
	if mine in [Mode.TEAM,Mode.GUILD] and other in [Mode.TEAM,Mode.GUILD]:
		return true
	return (mine==Mode.MORAL and peer.get(11,0)>0) or (other==Mode.MORAL and me.get(11,0)>0)

func candidate(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,training:bool,revive:bool) -> Dictionary:
	var chosen := {}
	var nearest := {}
	var distance := 800.0
	for id in players:
		if not data.nearby.has(id) or ((training or revive) and id!=target):
			continue
		var unit:Dictionary = players[id]
		if (unit.hp<=0)!=revive:
			continue
		var challenge:bool = id==data.duel_id or data.hostile.has(id)
		var attackable:bool = (challenge or data.relation[10]!=Mode.PEACE) and enemy(
			data.relation,data.nearby[id],allowed,challenge,data.members.has(id))
		if attackable==revive:
			continue
		if id==target:
			chosen = {"id":id,"point":unit.point}
		var gap := hero.distance_to(unit.point)
		if not training and gap<=distance and (not nearest or int(gap-distance)<0):
			distance = gap
			nearest = {"id":id,"point":unit.point}
	return chosen if not nearest else nearest
