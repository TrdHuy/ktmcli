extends RefCounted

const Casting = preload("res://game/casting.gd")
var next_attack := 0
var report_at := -1
var assigned := -1

func clear():
	next_attack = 0
	report_at = -1
	assigned = -1

func target(population:Dictionary,code:int,camp:int,hero:Vector2) -> int:
	if code<=0:
		return -1
	var nearest := -1
	var best := 800.0
	for id in population:
		var unit:Dictionary = population[id]
		if unit[11]!=code or not Casting.eligible(unit,camp):
			continue
		if id==assigned:
			return assigned
		var distance := hero.distance_to(Vector2(unit[6],unit[7]))
		if distance<best or (distance==best and nearest==-1):
			best = distance
			nearest = id
	return nearest

func tick(now:int,done:bool,objective:Dictionary,session:Dictionary,hero:Vector2,busy:bool) -> Dictionary:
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
	assigned = target(session.monsters,objective.id,session.camp,hero)
	if assigned<0:
		return {}
	next_attack = now+200
	return {"attack":assigned}
