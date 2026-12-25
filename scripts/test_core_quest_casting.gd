extends SceneTree

# Quest skill casts from ktmcore gameplay/tasks QuestCasting against the
# GDScript record: queueing, stopping, resets that keep or free the wire
# slot, and the checks that keep a delayed cast on one quest monster.
const QuestCasting = preload("res://src/game/quest_casting.gd")
const QuestCastingOld = preload("../out/baseline/game/quest_casting.gd")
const Tasks = preload("../out/baseline/game/tasks.gd")
const RUNS := 500
const STEPS := 80

# The task rows and table the field passes; ready uses the script rule.
class Book:
	var active := []
	var definitions := {}
	var host = Tasks.new()
	func ready(task:Dictionary) -> bool:
		host.definitions = definitions
		return host.ready_script(task)

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("quest_casting %s: %s != %s"%[label,actual,expected])

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 2036
	var valid := 0
	var asked := 0
	for run in RUNS:
		var tested := QuestCasting.new()
		var plain := QuestCastingOld.new()
		var book := Book.new()
		for id in [97,98]:
			book.definitions[str(id)] = {"TargetType":pick(rng,[0,1,4,8,13]),"TargetNum":rng.randi_range(1,3)}
		var session := {"monsters":{},"camp":pick(rng,[0,1,2])}
		for step in STEPS:
			match rng.randi_range(0,10):
				0,1:
					var args := [pick(rng,[97,98]),pick(rng,[23,24]),pick(rng,[41,42,43]),pick(rng,[5,6,7])]
					tested.queue_quest.callv(args)
					plain.script_queue_quest.callv(args)
				2:
					tested.stop_quest()
					plain.script_stop_quest()
				3:
					tested.reset()
					plain.script_quest_reset()
				4:
					tested.cancel_input()
					plain.script_cancel_input()
				5:
					# The field writes the casting fields between quest steps.
					var field:String = pick(rng,["selected","pending","chasing","waiting"])
					var value = rng.randi_range(0,1)==0 if field=="waiting" else pick(rng,[-1,5,6,7,41,42,43])
					tested.set(field,value)
					plain.set(field,value)
				6:
					session.monsters.clear()
					for id in [41,42,43]:
						if rng.randi_range(0,3):
							var row := {6:rng.randi_range(0,99),7:rng.randi_range(0,99),9:pick(rng,[0,5]),
								12:pick(rng,[-1,0,1,2]),17:pick(rng,[0,10])}
							if rng.randi_range(0,5):
								row[11] = pick(rng,[23,24])
							session.monsters[id] = row
					session.camp = pick(rng,[0,1,2])
				7:
					book.active.clear()
					for i in rng.randi_range(0,3):
						book.active.append({1:rng.randi_range(1,4),2:pick(rng,[96,97,98]),3:rng.randi_range(0,3)})
				10:
					# Line the scene and the quest log up with the pending cast.
					if plain.quest:
						session.monsters[plain.monster] = {6:1,7:2,9:5,11:plain.code,12:-1 if rng.randi_range(0,5)==0 else 1,17:0}
						session.camp = 0
						book.active = [{1:rng.randi_range(1,4),2:plain.quest,3:pick(rng,[0,0,3])}]
						book.definitions[str(plain.quest)] = {"TargetType":pick(rng,[1,4,13]),"TargetNum":2}
						tested.selected = plain.monster
						plain.selected = plain.monster
				_:
					var aligned := plain.quest and rng.randi_range(0,2)>0
					var goal := {"type":pick(rng,["monster","monster","monster","npc"]),
						"id":plain.code if aligned else pick(rng,[23,24])}
					if rng.randi_range(0,1):
						goal.db = book.active[0].get(1) if aligned and book.active and rng.randi_range(0,2) else rng.randi_range(1,4)
					var task:int = plain.quest if aligned else pick(rng,[97,98])
					var result:bool = tested.valid_quest(task,goal,book,session)
					expect(result,plain.script_valid_quest(task,goal,book,session),"valid %s"%goal)
					asked += 1
					if result:
						valid += 1
			expect(tested.quest_state(),plain.quest_state(),"state")
	if valid<100:
		push_error("quest_casting only %d valid of %d"%[valid,asked])
		failures += 1
	if failures:
		print("FAIL quest_casting %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS quest_casting %s %d checks %d of %d valid"%[mode,checks,valid,asked])
	quit()
