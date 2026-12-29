extends SceneTree

# The auto-fight run from ktmcore gameplay/combat_run against the GDScript
# run: configure with weapon and school limits, skill rotation by use count,
# cooldowns and costs, the main skill fallback, horse and radius pauses, and
# the walk home. The scene's own field writes happen between steps.
const CombatRun = preload("res://src/game/combat_run.gd")
const CombatRunOld = preload("../out/baseline/game/combat_run.gd")
const Spells = preload("res://src/game/spells.gd")
const RUNS := 150
const STEPS := 120

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("combat %s: %s != %s"%[label,actual,expected])

func cost(value:int) -> Dictionary:
	var column := []
	for i in 100:
		column.append(value+i)
	return {"1281":{"1":[0,1,column]}}

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for run in RUNS:
		var skills := {}
		for id in range(1,12):
			skills[str(id)] = {"ID":id,"Type":[1,5,3][rng.randi_range(0,2)],"TargetType":"enemy","WeaponLimit":[0,0,12,11][rng.randi_range(0,3)],
				"FactionID":[0,0,2][rng.randi_range(0,2)],"SubID":[0,0,1][rng.randi_range(0,2)],"SkillCostType":rng.randi_range(0,2),
				"RawPropertiesConfig":["cheap","dear","none"][rng.randi_range(0,2)]}
		var spells = Spells.new({"skills":skills,"curves":{"cheap":cost(0),"dear":cost(80),"none":{}}})
		var tested := CombatRun.new()
		var plain := CombatRunOld.new()
		var now := 0
		var learned := []
		for step in STEPS:
			now += rng.randi_range(0,4000)
			if rng.randi_range(0,10)==0 or learned.is_empty():
				learned = []
				for id in range(1,12):
					if rng.randi_range(0,3):
						learned.append({2:id,3:rng.randi_range(0,3),4:rng.randi_range(0,9000),5:rng.randi_range(0,2)*1000,6:0})
			var session := {"faction":rng.randi_range(0,2),"route":rng.randi_range(0,1),"now":rng.randi_range(0,9000),
				"learned":learned if rng.randi_range(0,15) else null,
				"vitals":{"values":[rng.randi_range(0,100),rng.randi_range(0,100),rng.randi_range(0,100)]},
				"auto_config":{1:{19:rng.randi_range(0,1)==1},3:{10:rng.randi_range(0,1)==1,1:rng.randi_range(0,1)==1,2:rng.randi_range(50,400)}}}
			var weapon:Dictionary = [{},{"Category":12},{"Category":13},{"Name":"x"}][rng.randi_range(0,3)]
			var origin := Vector2(rng.randf_range(-300,300),rng.randf_range(-300,300))
			match rng.randi_range(0,9):
				0:
					tested.reset()
					plain.script_reset()
				1:
					var fight := rng.randi_range(1,8)
					var map := rng.randi_range(1,3)
					tested.start(fight,map,origin,now)
					plain.script_start(fight,map,origin,now)
				2:
					var train := []
					var duel := []
					for i in rng.randi_range(0,5):
						train.append(rng.randi_range(1,12))
						duel.append(rng.randi_range(1,12))
					tested.configure(train,duel,session,spells,weapon)
					plain.script_configure(train,duel,session,spells,weapon)
				3,4:
					if plain.slots:
						var pk := rng.randi_range(0,1)==1
						var main := rng.randi_range(0,12)
						# Khác bản gốc: nút chính không bị giữ tới hết lượt (KiemTheMobile#402).
						plain.fallback = -1
						expect(tested.select(pk,main,session,spells),plain.script_select(pk,main,session,spells),"select")
				5:
					tested.used()
					plain.script_used()
				6:
					var horse := rng.randi_range(0,4)==0
					var target := rng.randi_range(0,1)==1
					expect(tested.before_attack(now,horse,target,origin,session.auto_config),
						plain.script_before_attack(now,horse,target,origin,session.auto_config),"before attack")
				7:
					var fight := rng.randi_range(1,8)
					var map := rng.randi_range(1,3)
					var idle := rng.randi_range(0,3)>0
					expect(tested.resume(now,fight,map,idle),plain.script_resume(now,fight,map,idle),"resume")
				_:
					# The scene writes these fields directly.
					match rng.randi_range(0,3):
						0:
							tested.return_at = 0
							plain.return_at = 0
						1:
							var training := rng.randi_range(0,1)==1
							tested.training = training
							plain.training = training
						_:
							var fight := rng.randi_range(1,8)
							tested.mode = fight
							plain.mode = fight
			expect(tested.state(),plain.state(),"state")
			expect(tested.slots.is_empty(),plain.slots.is_empty(),"configured")
	if failures:
		print("FAIL combat_run %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS combat_run %s %d checks"%[mode,checks])
	quit()
