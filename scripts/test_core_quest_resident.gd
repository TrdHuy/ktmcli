extends SceneTree

# Quest NPC lookups from ktmcore gameplay/interactions against the GDScript
# record: pickup polling and timeouts, resumes after walking, namesakes,
# interruptions and generation changes.
const QuestResident = preload("res://src/game/quest_resident.gd")
const QuestResidentOld = preload("../out/baseline/game/quest_resident.gd")
const RUNS := 150
const STEPS := 200

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("resident %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 7106
	for run in RUNS:
		var tested := QuestResident.new()
		var plain := QuestResidentOld.new()
		var units := []
		var now := 0
		var current := 1
		for step in STEPS:
			now += rng.randi_range(0,400)
			if rng.randi_range(0,4)==0:
				units = []
				for i in rng.randi_range(0,6):
					var row := [rng.randi_range(1,9),rng.randi_range(1,3),"NPC",rng.randi_range(-200,200),rng.randi_range(-200,200),0,
						rng.randi_range(0,5)==0]
					if rng.randi_range(0,6)==0:
						row.append(1)
					units.append(row)
			if rng.randi_range(0,9)==0:
				current += 1
			var hero := Vector2(rng.randi_range(-200,200),rng.randi_range(-200,200))
			if tested.selected!=-1 and rng.randi_range(0,1)==0:
				hero = tested.destination+Vector2(rng.randf_range(-1.2,1.2),0)
			match rng.randi_range(0,5):
				0:
					tested.reset()
					plain.script_reset()
				1:
					var id := rng.randi_range(1,9)
					var goal := Vector2(rng.randi_range(-200,200),rng.randi_range(-200,200))
					tested.resume(id,current,goal)
					plain.script_resume(id,current,goal)
				2:
					var path := []
					for i in rng.randi_range(0,2):
						path.append([tested.destination,Vector2(rng.randi_range(-9,9),0)][rng.randi_range(0,1)])
					expect(tested.interrupted(path,current),plain.script_interrupted(path,current),"interrupted")
				_:
					var code := rng.randi_range(1,3)
					var pickup := rng.randi_range(0,1)==0
					expect(tested.lookup(units,code,hero,current,pickup,now),plain.script_lookup(units,code,hero,current,pickup,now),"lookup")
			expect(tested.state(),plain.state(),"state")
	if failures:
		print("FAIL quest_resident %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS quest_resident %s %d checks"%[mode,checks])
	quit()
