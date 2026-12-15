extends RefCounted

var regular := -1
var independent := -1
var speed := 0

func update(session:Dictionary,factions:Dictionary):
	var faction:Dictionary = factions.get(str(session.get("faction",0)),{})
	var branch:Dictionary = faction.get("Subs",{}).get(str(session.get("route",0)),{})
	# Unity re-evaluates the current route and speed on each check.
	speed = session.get("attack_speed" if branch.get("IsPhysical",true) else "cast_speed",0)

func confirm(skill:Dictionary,now:int):
	if skill.get("IsSkillNoAddAttackSpeedCooldown",false):
		independent = now
	else:
		regular = now

func ready(now:int) -> bool:
	if independent>=0 and now-independent<100:
		return false
	return regular<0 or now-regular>=800-6*clampi(speed,0,100)
