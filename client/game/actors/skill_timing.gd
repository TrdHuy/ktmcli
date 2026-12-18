extends RefCounted

static var battle_core := KtmBattle.new()

var regular := -1
var independent := -1
var speed := 0
var attack_speed := 0
var cast_speed := 0
var action_end := -1

func update(session:Dictionary,factions:Dictionary):
	var faction:Dictionary = factions.get(str(session.get("faction",0)),{})
	var branch:Dictionary = faction.get("Subs",{}).get(str(session.get("route",0)),{})
	# Unity re-evaluates the current route and speed on each check.
	attack_speed = session.get("attack_speed",0)
	cast_speed = session.get("cast_speed",0)
	speed = attack_speed if branch.get("IsPhysical",true) else cast_speed

func confirm(skill:Dictionary,now:int):
	var value:Array = battle_core.confirm(skill,now,attack_speed,cast_speed,regular,independent,action_end)
	regular = value[0]
	independent = value[1]
	action_end = value[2]

func ready(now:int) -> bool:
	return battle_core.ready(now,regular,independent,speed)
