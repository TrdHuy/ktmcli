extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")
static var gathering_core := KtmGathering.new()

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
# The core returns the next state, alone or beside a result.
func applied(decided:Dictionary):
	var next:Dictionary = decided.get("state",decided)
	apply(next)
	if not decided.has("state"):
		return null
	var result := decided.duplicate()
	result.erase("state")
	return result

func begin_quest(now:int):
	applied(gathering_core.call_step(state(),"begin_quest",now))

func stop_quest():
	applied(gathering_core.call_step(state(),"stop_quest",0))

# The half-second wait is already running. The next completion and
# progress checks happen only after the interaction and its cooldown.
func pending_click() -> bool:
	return gathering_core.pending_click(state())

func reset_progress():
	applied(gathering_core.call_step(state(),"reset_progress",0))

func clear():
	applied(gathering_core.call_step(state(),"clear",0))

func update(event:Dictionary,delta:float) -> Dictionary:
	var kind = event.get(1)
	var started:bool = kind==1
	var shown = applied(gathering_core.update(state(),kind if kind is int else 0,event[2] if started else 0.0,event[3] if started else 0.0,
		(event[4] if event[4]!=null else "") if started else "",delta))
	return shown.get("progress",{})

func tick(now:int,code:int,hero:Vector2,points:Dictionary,busy:bool,terrain,order:Variant=null) -> Dictionary:
	var rows := []
	for row in Registry.matches(Registry.Kind.GATHER,Registry.Family.SPRITE,points,order):
		rows.append([row[1],row[2],Vector2(row[4],row[5])])
	return applied(gathering_core.tick(state(),now,code,hero,rows,busy,terrain.ground() if terrain else []))
