extends RefCounted

const Conditions = preload("conditions.gd")

# A newly built model receives a timed stand. Revival is an ordinary stand.
static func stand(unit:Dictionary,fresh:bool):
	interrupt(unit)
	unit.fight = 0.0
	unit.action = "fightstand" if fresh else "normalstand1"
	unit.period = 1.0
	unit.left = 0.5 if fresh else 0.0
	unit.span = unit.left
	unit.phase = 0.0

# Các khóa cảnh đọc thẳng (game/stage), ghi lại mỗi khung trước khi xếp cảnh.
static func show(unit:Dictionary):
	unit.facing = unit.motion.facing
	unit.depth = (unit.conditions.opacity if unit.has("conditions") else unit.opacity).depth
	if unit.has("dash"):
		unit.trail = unit.dash.trail
		unit.dash_time = unit.dash.duration
	else:
		unit.erase("trail")
		unit.erase("dash_time")

static func interrupt(unit:Dictionary):
	unit.erase("queued")
	unit.erase("paused")
	unit.left = 0.0

static func wound_job(unit:Dictionary,span:float) -> Dictionary:
	return {"name":"wound","span":span,"count":1,"direction":unit.motion.facing}

static func wound(unit:Dictionary,span:float,due:=true):
	request(unit,wound_job(unit,span),due)

static func cast(unit:Dictionary,event:Dictionary,skill:Dictionary,due:=true):
	var count := int(skill.FixedAttackActionCount)
	var span := 0.7
	if count<=0:
		span = 0.2 if skill.IsSkillNoAddAttackSpeedCooldown else 0.7-0.006*clampi(event.speed,0,100)
	request(unit,{"name":"attack2" if event.special else "attack1",
		"span":span,"count":maxi(count,1),"direction":event.direction},due)

static func request(unit:Dictionary,job:Dictionary,due:=true):
	if not due or unit.conditions.active.has(Conditions.STUN):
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

static func advance(unit:Dictionary,dt:float,due:=true) -> bool:
	unit.fight = maxf(0.0,unit.fight-dt)
	if not due:
		if unit.has("paused") or unit.conditions.stunned():
			return false
		unit.left = maxf(0.0,unit.left-dt)
		return true
	# Refresh runs after status expiry and before processing the next action.
	# Knockback and drag still request their own wound when the event arrives.
	if unit.action!="wound" and unit.conditions.active.has(Conditions.HURT):
		unit.queued = wound_job(unit,unit.conditions.active[Conditions.HURT])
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
