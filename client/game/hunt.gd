extends RefCounted

const Intervals = preload("res://game/combat_intervals.gd")

const Target = preload("res://game/auto_target.gd")
static var battle_core := KtmBattle.new()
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

func snapshot() -> Dictionary:
	return {"next_attack":next_attack,"report_at":report_at,"assigned":assigned,
		"changed":changed,"hp":hp,"failed":failed,"previous":previous,
		"stationary":stationary,"ignored":ignored.duplicate()}

func restore(state:Dictionary):
	next_attack = state.next_attack
	report_at = state.report_at
	assigned = state.assigned
	changed = state.changed
	hp = state.hp
	failed = state.failed
	previous = state.previous
	stationary = state.stationary
	ignored = state.ignored

static func log_recovery(map_id:int,skill_id:int,row:Array):
	if OS.is_debug_build() and not row.is_empty():
		print("[AutoFight] Target recovery map=",map_id," target=",row[0]," skill=",skill_id,
			" previousHp=",row[1]," currentHp=",row[2]," msSinceHpChangeOrRetarget=",row[3],
			" missTimeoutMs=",Intervals.MISS," stationaryLoops=",row[4]," isMoving=",str(row[5]).capitalize(),
			" missTimeoutReached=",str(row[6]).capitalize()," chasePathFailed=",str(row[7]).capitalize())

func tick(now:int,done:bool,objective:Dictionary,session:Dictionary,hero:Vector2,busy:bool,moving:=false,radius:=-1,
		map_id:=0,skill_id:=0) -> Dictionary:
	var state := snapshot()
	var action:Dictionary = battle_core.hunt_step(state,session,hero,now,objective.get("id",0),done,
		objective.get("type","")=="monster",busy,moving,radius,false)
	log_recovery(map_id,skill_id,state.get("recovery",[]))
	restore(state)
	return action

func replace_target(now:int,session:Dictionary,code:int,hero:Vector2) -> int:
	var state := {}
	var action := {}
	state = snapshot()
	action = battle_core.hunt_step(state,session,hero,now,code,false,true,false,false,-1,true)
	restore(state)
	return action.attack
