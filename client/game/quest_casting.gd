extends "res://game/casting.gd"

# The delayed cast belongs to one quest and one concrete monster, even when
# the replacement target has the same template or uses the same skill.
var quest := 0
var monster := -1
var code := 0
var skill_id := -1

func queue_quest(task:int,template:int,unit:int,id:int):
	quest = task
	monster = unit
	code = template
	skill_id = id
	selected = unit
	pending = id

func stop_quest():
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
	stop_quest()
	super.reset()

func valid_quest(task:int,goal:Dictionary,tasks,session:Dictionary) -> bool:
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
	# There is no sequence number in the skill result. Cancelling a local
	# pursuit must not free its wire slot for another request.
	var outstanding := waiting
	reset()
	waiting = outstanding
