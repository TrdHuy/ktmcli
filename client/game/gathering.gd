extends RefCounted

const EnemyOrder = preload("res://game/enemy_order.gd")
const Registry = preload("res://game/actors/scene_objects.gd")
const Coordinates = preload("res://game/world/coordinates.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")

var text := ""
var current := 0.0
var duration := 0.0
var next_click := 0
var approach := -1
var quest := false
var resume_at := 0

# ktmcore/gameplay: gathering steps run in ktmcore gameplay/interactions on
# the state kept here. Camp and the scene also write these fields, so each
# step loads them and writes the new values back.
func state() -> Dictionary:
	return {"text":text,"current":current,"duration":duration,"next_click":next_click,"resume_at":resume_at,
		"approach":approach,"quest":quest}

func apply(next:Dictionary):
	text = next.text
	current = next.current
	duration = next.duration
	next_click = next.next_click
	resume_at = next.resume_at
	approach = next.approach
	quest = next.quest

func routed(label:String,native:Callable,script:Callable):
	var core = Core.stateless("gameplay",&"KtmGathering")
	if not core:
		return script.call()
	var decided:Dictionary = native.call(core,state())
	var next:Dictionary = decided
	var result = null
	if decided.has("state"):
		next = decided.state
		result = decided.duplicate()
		result.erase("state")
	if Core.mode("gameplay")=="native":
		apply(next)
		return result
	var original = script.call()
	Core.check("gameplay",label,[result,next],[original,state()])
	return original

func begin_quest(now:int):
	routed("gather begin",func(core,gather): return core.call_step(gather,"begin_quest",now),script_begin_quest.bind(now))

func script_begin_quest(now:int):
	script_stop_quest()
	quest = true
	if duration<=0:
		next_click = now+500

func stop_quest():
	routed("gather stop",func(core,gather): return core.call_step(gather,"stop_quest",0),script_stop_quest)

func script_stop_quest():
	quest = false
	resume_at = 0
	next_click = 0
	approach = -1

# The half-second wait is already running. The next completion and
# progress checks happen only after the interaction and its cooldown.
func pending_click() -> bool:
	return Core.route("gameplay",&"KtmGathering","gather pending",func(core): return core.pending_click(state()),
		script_pending_click)

func script_pending_click() -> bool:
	return quest and next_click>0 and approach<0

func reset_progress():
	routed("gather reset",func(core,gather): return core.call_step(gather,"reset_progress",0),script_reset_progress)

func script_reset_progress():
	text = ""
	current = 0
	duration = 0

func clear():
	routed("gather clear",func(core,gather): return core.call_step(gather,"clear",0),script_clear)

func script_clear():
	script_reset_progress()
	script_stop_quest()

func update(event:Dictionary,delta:float) -> Dictionary:
	var kind = event.get(1)
	var started:bool = kind==1
	var shown = routed("gather update",func(core,gather):
		return core.update(gather,kind if kind is int else 0,event[2] if started else 0.0,event[3] if started else 0.0,
			(event[4] if event[4]!=null else "") if started else "",delta),
		func():
			var progress := script_update(event,delta)
			return {"progress":progress} if progress else {})
	return shown.get("progress",{})

func script_update(event:Dictionary,delta:float) -> Dictionary:
	if event.get(1)==2:
		script_reset_progress()
		if not script_pending_click():
			approach = -1
			next_click = 0
	elif event.get(1)==1:
		duration = event[2]
		current = event[3]
		text = event[4] if event[4]!=null else ""
	if duration<=0 or current>duration:
		script_reset_progress()
		return {}
	var percent := int(Vector2(Vector2(current/duration,0).x*100,0).x)
	current = Vector2(current+delta,0).x
	return {"text":text,"percent":percent}

func tick(now:int,code:int,hero:Vector2,points:Dictionary,busy:bool,terrain,order:Variant=null) -> Dictionary:
	return routed("gather tick",func(core,gather):
		var rows := []
		for row in Registry.matches(Registry.Kind.GATHER,Registry.Family.SPRITE,points,order):
			rows.append([row[1],row[2],Vector2(row[4],row[5])])
		return core.tick(gather,now,code,hero,rows,busy,terrain.walkable if terrain else Callable()),
		script_tick.bind(now,code,hero,points,busy,terrain,order))

func script_tick(now:int,code:int,hero:Vector2,points:Dictionary,busy:bool,terrain,order:Variant=null) -> Dictionary:
	# Wait a second after each interaction. Only then check the progress
	# window and start the next half-second delay.
	if quest and approach<0 and now<resume_at:
		return {}
	if duration>0 and not script_pending_click():
		next_click = 0
		return {}
	if busy or now<next_click:
		return {}
	if next_click==0 and approach<0:
		next_click = now+500
		return {}
	var candidates := []
	for row in Registry.matches(Registry.Kind.GATHER,Registry.Family.SPRITE,points,order):
		if row[2]!=code or (approach>=0 and row[1]!=approach):
			continue
		var pos := Vector2(row[4],row[5])
		candidates.append({"id":row[1],"target":pos,"distance":hero.distance_to(pos)})
	EnemyOrder.sort(candidates)
	if quest:
		# Arrival invokes the click callback without restarting the wait.
		if approach<0:
			resume_at = now+1000
		next_click = 0
	else:
		next_click = now+1500
	approach = -1
	if not candidates:
		return {"warning":"Không tìm thấy mục tiêu nào xung quanh!"}
	var nearest:int = candidates[0].id
	var target:Vector2 = candidates[0].target
	if candidates[0].distance<=50:
		return {"collect":nearest}
	var point := Coordinates.approach(hero,target)
	if not terrain.walkable(point):
		point = target
	if not terrain.walkable(point):
		return {"warning":"Vị trí này không đến được!"}
	approach = nearest
	next_click = now
	return {"walk":point}
