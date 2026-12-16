extends RefCounted

const Core = preload("res://game/battle_core.gd")

# Unity compares whole elapsed milliseconds with a single-precision
# duration. Round after each operation, once per speed, not on every tick.
static var attack_windows := build_windows()

static func build_windows() -> PackedInt32Array:
	var windows := PackedInt32Array()
	var limits := PackedFloat32Array([0.2,0.8])
	var step := PackedFloat32Array([limits[1]-limits[0]])
	var spread := step[0]
	for rate in 101:
		step[0] = rate/100.0
		step[0] = 1.0-step[0]
		step[0] *= spread
		step[0] += limits[0]
		step[0] *= 1000.0
		windows.append(ceili(step[0]))
	return windows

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
	var bridge := Core.bridge()
	if not bridge:
		script_confirm(skill,now)
		return
	var value:Array = bridge.confirm(skill,now,attack_speed,cast_speed,regular,independent,action_end)
	if Core.mode=="native":
		regular = value[0]
		independent = value[1]
		action_end = value[2]
		return
	script_confirm(skill,now)
	Core.compare("confirm",value,[regular,independent,action_end])

func script_confirm(skill:Dictionary,now:int):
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
	var bridge := Core.bridge()
	if not bridge:
		return script_ready(now)
	var actual:bool = bridge.ready(now,regular,independent,speed)
	if Core.mode=="native":
		return actual
	var expected := script_ready(now)
	Core.compare("ready",actual,expected)
	return expected

func script_ready(now:int) -> bool:
	if independent>=0 and now-independent<100:
		return false
	return regular<0 or now-regular>=attack_windows[clampi(speed,0,100)]
