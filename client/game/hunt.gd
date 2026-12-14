extends RefCounted

const Casting = preload("res://game/casting.gd")
var next_attack := 0
var report_at := -1
var assigned := -1
var changed := 0
var hp := 0
var failed := -1
var previous := Vector2.INF
var stationary := 0
var ignored := {}

static func recover(elapsed:int,loops:int,path_failed:bool) -> bool:
	return path_failed or (elapsed>=5000 and loops>100)

func path_failed(id:int):
	if id==assigned:
		failed = id

func clear():
	next_attack = 0
	report_at = -1
	assigned = -1
	failed = -1
	stationary = 0
	previous = Vector2.INF
	ignored.clear()

func target(population:Dictionary,code:int,camp:int,hero:Vector2,exclude:Dictionary={}) -> int:
	if code<=0:
		return -1
	var nearest := -1
	var best := 800.0
	for id in population:
		var unit:Dictionary = population[id]
		if exclude.has(id) or unit[11]!=code or not Casting.eligible(unit,camp):
			continue
		if id==assigned:
			return assigned
		var distance := hero.distance_to(Vector2(unit[6],unit[7]))
		if distance<best or (distance==best and nearest==-1):
			best = distance
			nearest = id
	return nearest

func tick(now:int,done:bool,objective:Dictionary,session:Dictionary,hero:Vector2,busy:bool,moving:=false) -> Dictionary:
	if done or report_at>=0:
		if report_at<0:
			report_at = now+1000
			return {"stop":true}
		if now>=report_at:
			clear()
			return {"report":true}
		return {}
	if busy or now<next_attack or objective.type!="monster":
		return {}
	next_attack = now+200
	stationary = mini(stationary+1,101) if hero==previous else 0
	previous = hero
	var units:Dictionary = session.monsters
	var next := target(units,objective.id,session.camp,hero)
	if next>=0 and next==assigned:
		var current:int = units[next][9]
		var progress := current!=hp
		if progress:
			changed = now
			ignored.clear()
		var elapsed := now-changed
		var blocked := failed==assigned and not progress
		failed = -1
		var stuck := recover(elapsed,stationary,blocked)
		if stuck or (elapsed>=5000 and not moving):
			if stuck:
				if OS.is_debug_build():
					print("[AutoFight] recovery target=",assigned," hp=",hp," -> ",current," ms=",elapsed,
						" stationary=",stationary," moving=",moving," failed=",blocked)
				stationary = 0
			ignored[assigned] = true
			next = target(units,objective.id,session.camp,hero,ignored)
	if next!=assigned:
		changed = now
		failed = -1
		assigned = next
	if assigned<0:
		return {}
	hp = units[assigned][9]
	return {"attack":assigned}
