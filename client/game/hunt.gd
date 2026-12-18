extends RefCounted

const Intervals = preload("res://game/combat_intervals.gd")

const Target = preload("res://game/auto_target.gd")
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
	return path_failed or (elapsed>=Intervals.MISS and loops>100)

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

func target(population:Dictionary,code:int,camp:int,hero:Vector2,exclude:Dictionary={},radius:=-1,config:Dictionary={},creatures:Dictionary={}) -> int:
	if code<=0:
		return -1
	var current:Dictionary = population.get(assigned,{})
	if current and not exclude.has(assigned) and current[11]==code and Target.Casting.eligible(current,camp):
		return assigned
	var data := {"monsters":population,"camp":camp,"auto_config":config,"creatures":creatures}
	return Target.search(data,{},hero,false,{},radius,false,false,code,exclude,-1)

func tick(now:int,done:bool,objective:Dictionary,session:Dictionary,hero:Vector2,busy:bool,moving:=false,radius:=-1,
		map_id:=0,skill_id:=0) -> Dictionary:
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
	next_attack = now+Intervals.LOOP
	stationary = mini(stationary+1,101) if hero==previous else 0
	previous = hero
	var units:Dictionary = session.monsters
	var next := target(units,objective.id,session.camp,hero,{},radius,session.get("auto_config",{}),session.get("creatures",{}))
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
		if stuck or (elapsed>=Intervals.MISS and not moving):
			if stuck:
				if OS.is_debug_build():
					var timeout := recover(elapsed,stationary,false)
					print("[AutoFight] Target recovery map=",map_id," target=",assigned," skill=",skill_id,
						" previousHp=",hp," currentHp=",current," msSinceHpChangeOrRetarget=",elapsed,
						" missTimeoutMs=",Intervals.MISS," stationaryLoops=",stationary," isMoving=",str(moving).capitalize(),
						" missTimeoutReached=",str(timeout).capitalize()," chasePathFailed=",str(blocked).capitalize())
				stationary = 0
			ignored[assigned] = true
			next = target(units,objective.id,session.camp,hero,ignored,-1,{},session.get("creatures",{}))
	if next!=assigned:
		changed = now
		failed = -1
		assigned = next
	if assigned<0:
		return {}
	hp = units[assigned][9]
	return {"attack":assigned}

func replace_target(now:int,session:Dictionary,code:int,hero:Vector2) -> int:
	assigned = target(session.monsters,code,session.camp,hero,{assigned:true},-1,session.get("auto_config",{}),session.get("creatures",{}))
	changed = now
	failed = -1
	hp = session.monsters.get(assigned,{}).get(9,0)
	return assigned
