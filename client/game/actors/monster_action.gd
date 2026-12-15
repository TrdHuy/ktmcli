extends RefCounted

const Conditions = preload("res://game/actors/conditions.gd")

# A newly built model receives a timed stand. Revival is an ordinary stand.
static func stand(unit:Dictionary,fresh:bool):
	interrupt(unit)
	unit.fight = 0.0
	unit.action = "fightstand" if fresh else "normalstand1"
	unit.period = 1.0
	unit.left = 0.5 if fresh else 0.0
	unit.span = unit.left
	unit.phase = 0.0

static func interrupt(unit:Dictionary):
	unit.erase("queued")
	unit.erase("paused")
	unit.left = 0.0

static func wound(unit:Dictionary,span:float):
	request(unit,{"name":"wound","span":span,"count":1,"direction":unit.motion.facing})

static func cast(unit:Dictionary,event:Dictionary,skill:Dictionary):
	var count := int(skill.FixedAttackActionCount)
	var span := 0.7
	if count<=0:
		span = 0.2 if skill.IsSkillNoAddAttackSpeedCooldown else 0.7-0.006*clampi(event.speed,0,100)
	request(unit,{"name":"attack2" if event.special else "attack1",
		"span":span,"count":maxi(count,1),"direction":event.direction})

static func request(unit:Dictionary,job:Dictionary):
	if unit.conditions.active.has(Conditions.STUN):
		unit.queued = job
	else:
		start(unit,job)

static func start(unit:Dictionary,job:Dictionary):
	interrupt(unit)
	if unit.has("dash"):
		unit.dash.stop_trail()
	unit.animation_serial = unit.get("animation_serial",0)+1
	unit.motion.facing = job.direction
	unit.action = job.name
	unit.attack_count = job.count
	unit.left = job.span
	unit.span = job.span
	unit.period = job.span/job.count
	unit.phase = 0.0
	if job.name!="wound":
		unit.fight = 10.0

static func advance(unit:Dictionary,dt:float) -> bool:
	unit.fight = maxf(0.0,unit.fight-dt)
	if unit.conditions.active.has(Conditions.STUN):
		if unit.left>0 and not unit.has("paused"):
			unit.paused = maxf(0.0,unit.get("span",unit.left)-unit.left)
		return false
	if unit.has("queued"):
		start(unit,unit.queued)
		return false
	if unit.has("paused"):
		unit.left = unit.paused
		unit.span = unit.left
		unit.erase("paused")
	unit.left = maxf(0.0,unit.left-dt)
	return true
