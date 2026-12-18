extends "res://game/casting.gd"
static var quest_casting_core := KtmQuestCasting.new()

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
# Steps return the next state, questions return their answer.
func adopted(decided):
	if not decided is Dictionary:
		return decided
	apply(decided)
	quest = decided.quest
	monster = decided.monster
	code = decided.code
	skill_id = decided.skill_id
	return null

func queue_quest(task:int,template:int,unit:int,id:int):
	adopted(quest_casting_core.queue_quest(quest_state(),task,template,unit,id))

func stop_quest():
	adopted(quest_casting_core.stop_quest(quest_state()))

func reset():
	adopted(quest_casting_core.reset(quest_state()))

func valid_quest(task:int,goal:Dictionary,tasks,session:Dictionary) -> bool:
	var row:Dictionary = session.monsters.get(monster,{})
	var rows := mob_rows({monster:row}) if row.get(11) is int else []
	return adopted(quest_casting_core.valid_quest(quest_state(),task,goal,rows[0] if rows else [],row.get(11),session.camp,
		tasks.active,tasks.definitions))

func cancel_input():
	adopted(quest_casting_core.cancel_input(quest_state()))
