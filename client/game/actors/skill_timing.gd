extends RefCounted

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
	# Movement waits for the current attack as well as the skill timer.
	# Unlike the timer, the action uses the skill's speed at cast time.
	var action:int = skill.get("CastActionID",0)
	if action in [9,11]:
		var rate := attack_speed if skill.get("IsPhysical",true) else cast_speed
		var duration := 700-6*clampi(rate,0,100)
		if action==9 and skill.get("FixedAttackActionCount",-1)!=-1:
			duration = 700
		elif skill.get("IsSkillNoAddAttackSpeedCooldown",false):
			duration = 200
		action_end = now+duration
	if skill.get("IsSkillNoAddAttackSpeedCooldown",false):
		independent = now
	else:
		regular = now

func ready(now:int) -> bool:
	if independent>=0 and now-independent<100:
		return false
	return regular<0 or now-regular>=800-6*clampi(speed,0,100)
