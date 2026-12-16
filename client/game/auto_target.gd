extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")
const EnemyOrder = preload("res://game/enemy_order.gd")
const Core = preload("res://game/battle_core.gd")

const Intervals = preload("res://game/combat_intervals.gd")

const Casting = preload("res://game/casting.gd")
const Relations = preload("res://game/relations.gd")
const CONQUERS := [0,2,5,4,1,3]
const NORMAL_TYPES := [0,5,6,8,9]
const RANGE := 800.0

var attacker := -1
var until := 0
var queued := -1
var last := -1
var hp := 0
var changed := 0
var failed := -1
var ignored := {}
var hit := {}
var attempts := 0

func reset():
	attacker = -1
	until = 0
	queued = -1
	last = -1
	hp = 0
	changed = 0
	failed = -1
	ignored.clear()
	hit.clear()
	attempts = 0

func force(now:int,id:int,players:Dictionary,enabled:bool,quest:bool):
	if not enabled or quest:
		return
	var actor:Dictionary = players.get(id,{})
	if actor and actor.hp>0 and not actor.get("dead",false):
		attacker = id
		until = now+20000
		remember(now,id,actor.hp)

func remember(now:int,id:int,life:int):
	last = id
	hp = life
	changed = now
	failed = -1

func path_failed(id:int,active:bool):
	if active and id==last:
		failed = id

func advance(now:int):
	if attacker!=-1 and now>=until:
		attacker = -1

static func challenge(data:Dictionary,players:Dictionary,id:int,allowed:bool) -> bool:
	var actor:Dictionary = players.get(id,{})
	return not actor.is_empty() and Relations.alive(data,id,actor) and Relations.attackable(data,id,allowed)

static func element(factions:Dictionary,faction:int) -> int:
	return int(factions.get(str(faction),{}).get("Elemental",0))

static func prefer(a:Dictionary,b:Dictionary,elemental:bool,health:bool) -> bool:
	if not b:
		return true
	if elemental and a.conquers!=b.conquers:
		return not a.conquers
	if health and a.hp!=b.hp:
		# The two-checkbox branch orders HP descending in the reference.
		return a.hp>b.hp if elemental else a.hp<b.hp
	return false # Stable priority ties preserve the distance ordering.

static func search(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,factions:Dictionary,
		radius:int,pk:bool,only_players:bool,code:int,exclude:Dictionary,skip:int) -> int:
	var bridge := Core.bridge()
	if not bridge:
		return script_search(data,players,hero,allowed,factions,radius,pk,only_players,code,exclude,skip)
	var peers := []
	var source := element(factions,data.get("faction",0))
	if allowed:
		for id in Registry.matches(Registry.Kind.PLAYER,Registry.Family.SPRITE,players,data.get("player_slots"),true):
			if not challenge(data,players,id,allowed):
				continue
			var actor:Dictionary = players[id]
			peers.append([id,actor.hp,actor.point,element(factions,data.nearby[id].get(4,0))])
	var actual:int = bridge.search(data,peers,hero,source,radius,pk,only_players,code,exclude,skip)
	if Core.mode=="native":
		return actual
	var expected := script_search(data,players,hero,allowed,factions,radius,pk,only_players,code,exclude,skip)
	Core.compare("search",actual,expected)
	return expected

static func script_search(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,factions:Dictionary,
		radius:int,pk:bool,only_players:bool,code:int,exclude:Dictionary,skip:int) -> int:
	var config:Dictionary = data.get("auto_config",{})
	var farm:Dictionary = config.get(3,{})
	var prefs:Dictionary = config.get(1,{})
	var elemental:bool = pk and prefs.get(10,false)
	var health:bool = prefs.get(9,false) if pk else farm.get(7,false)
	# MainGame enumerates other players before monsters. Range, ignored IDs
	# and caller-specific filters apply only after sorting valid enemies.
	var rows := []
	if allowed:
		var source := element(factions,data.get("faction",0))
		for id in Registry.matches(Registry.Kind.PLAYER,Registry.Family.SPRITE,players,data.get("player_slots"),true):
			if not challenge(data,players,id,allowed):
				continue
			var other := element(factions,data.nearby[id].get(4,0))
			rows.append({"id":id,"hp":players[id].hp,"distance":hero.distance_to(players[id].point),
				"player":true,"matches":code<=0,
				"conquers":source>=0 and source<CONQUERS.size() and CONQUERS[source]==other})
	var creatures:Dictionary = data.get("creatures",{})
	var monsters:Dictionary = data.get("monsters",{})
	for id in Registry.matches(Registry.Kind.MONSTER,Registry.Family.SPRITE,monsters,data.get("monster_slots"),true):
		var mob:Dictionary = monsters[id]
		if not Casting.eligible(mob,data.camp):
			continue
		var matches:bool = mob[11]==code if code>0 else not farm.get(6,false) or mob[17] in NORMAL_TYPES
		rows.append({"id":id,"hp":mob[9],"distance":hero.distance_to(Casting.mob_position(id,mob,creatures)),
			"player":false,"matches":not only_players and matches,"conquers":false})
	EnemyOrder.sort(rows)
	var target := {}
	var nearest := -1
	for row in rows:
		if not row.matches or row.id==skip or exclude.has(row.id):
			continue
		if nearest==-1 and row.distance<=RANGE:
			nearest = row.id
		if row.distance>radius:
			continue
		if (pk and (elemental or health) and not row.player) or (not pk and health and row.player):
			continue
		if prefer(row,target,elemental,health):
			target = row
	return target.id if target else nearest

func find(data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,factions:Dictionary,pk:bool,
		radius:=-1,exclude:Dictionary={},skip:=-1) -> int:
	if pk or attacker!=-1:
		if attacker!=-1 and players.has(attacker):
			var actor:Dictionary = players[attacker]
			if actor.hp<=0 or actor.get("dead",false):
				attacker = -1
			elif hero.distance_to(actor.point)<600:
				return attacker
		var rival := search(data,players,hero,allowed,factions,radius,pk,true,0,exclude,skip)
		if pk or rival!=-1:
			return rival
	return search(data,players,hero,allowed,factions,radius,false,false,0,exclude,skip)

func choose(now:int,data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,factions:Dictionary,pk:bool,radius:int) -> int:
	advance(now)
	var mob:Dictionary = data.monsters.get(last,{})
	# Live players are rescanned; a surviving monster remains the target.
	var id := last if not pk and mob and mob[9]>0 else find(data,players,hero,allowed,factions,pk,radius)
	var life:int = data.monsters.get(id,{}).get(9,players.get(id,{}).get("hp",0))
	if id!=last:
		remember(now,id,life)
	elif id!=-1:
		var progress := life>0 and hp!=life
		if progress:
			ignored.clear()
			changed = now
			hp = life
		if not progress and (failed==id or now-changed>=Intervals.MISS):
			ignored[id] = true
			id = find(data,players,hero,allowed,factions,pk,-1,ignored,last)
		elif progress and not pk and data.get("auto_config",{}).get(3,{}).get(3,1)==2:
			if attempts>5:
				hit.clear()
				attempts = 0
			hit[id] = true
			attempts += 1
			id = find(data,players,hero,allowed,factions,pk,-1,hit,last)
		failed = -1
		if id!=last:
			remember(now,id,data.monsters.get(id,{}).get(9,players.get(id,{}).get("hp",0)))
	return id

func replace_target(now:int,data:Dictionary,players:Dictionary,hero:Vector2,allowed:bool,factions:Dictionary,pk:bool) -> int:
	var id := find(data,players,hero,allowed,factions,pk,-1,{},last)
	remember(now,id,data.monsters.get(id,{}).get(9,players.get(id,{}).get("hp",0)))
	queued = -1
	return id
