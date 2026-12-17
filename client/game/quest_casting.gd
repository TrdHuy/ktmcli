extends "res://game/casting.gd"

# The delayed cast belongs to one quest and one concrete monster, even when
# the replacement target has the same template or uses the same skill.
var quest := 0
var monster := -1
var code := 0
var skill_id := -1

# ktmcore/gameplay: the quest cast runs in ktmcore gameplay/tasks
# QuestCasting on the casting state plus the quest fields kept here.
func quest_state() -> Dictionary:
	var result := state()
	result.merge({"quest":quest,"monster":monster,"code":code,"skill_id":skill_id})
	return result

func apply_quest(next:Dictionary):
	apply(next)
	quest = next.quest
	monster = next.monster
	code = next.code
	skill_id = next.skill_id

# Run one quest step in the core; compare keeps the script result.
func quest_routed(label:String,native:Callable,script:Callable):
	var core = Core.stateless("gameplay",&"KtmQuestCasting")
	if not core:
		return script.call()
	var before := quest_state()
	var decided = native.call(core,before)
	if Core.mode("gameplay")=="native":
		if decided is Dictionary:
			apply_quest(decided)
			return null
		return decided
	var original = script.call()
	Core.check("gameplay",label,decided,quest_state() if decided is Dictionary else original)
	return original

func queue_quest(task:int,template:int,unit:int,id:int):
	quest_routed("quest queue",func(core,cast): return core.queue_quest(cast,task,template,unit,id),
		script_queue_quest.bind(task,template,unit,id))

func script_queue_quest(task:int,template:int,unit:int,id:int):
	quest = task
	monster = unit
	code = template
	skill_id = id
	selected = unit
	pending = id

func stop_quest():
	quest_routed("quest stop",func(core,cast): return core.stop_quest(cast),script_stop_quest)

func script_stop_quest():
	if not quest:
		return
	if chasing==skill_id:
		chasing = -1
	if pending==skill_id:
		pending = -1
	# Keep the current selection and any outstanding server acknowledgement.
	quest = 0
	monster = -1
	code = 0
	skill_id = -1

func reset():
	quest_routed("quest reset",func(core,cast): return core.reset(cast),script_quest_reset)

func script_quest_reset():
	script_stop_quest()
	script_reset()

func valid_quest(task:int,goal:Dictionary,tasks,session:Dictionary) -> bool:
	return quest_routed("quest valid",func(core,cast):
		var row:Dictionary = session.monsters.get(monster,{})
		var rows := mob_rows({monster:row}) if row.get(11) is int else []
		return core.valid_quest(cast,task,goal,rows[0] if rows else [],row.get(11),session.camp,
			tasks.active,tasks.definitions),
		script_valid_quest.bind(task,goal,tasks,session))

func script_valid_quest(task:int,goal:Dictionary,tasks,session:Dictionary) -> bool:
	if task!=quest or selected!=monster or goal.get("type")!="monster" or goal.get("id")!=code:
		return false
	var row:Dictionary = session.monsters.get(monster,{})
	if row.get(11)!=code or not eligible(row,session.camp):
		return false
	for active in tasks.active:
		if active[2]==quest and (not goal.has("db") or active.get(1)==goal.db):
			return not tasks.ready(active)
	return false

func cancel_input():
	quest_routed("quest cancel",func(core,cast): return core.cancel_input(cast),script_cancel_input)

func script_cancel_input():
	# There is no sequence number in the skill result. Cancelling a local
	# pursuit must not free its wire slot for another request.
	var outstanding := waiting
	script_quest_reset()
	waiting = outstanding
