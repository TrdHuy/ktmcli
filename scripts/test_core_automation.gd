extends SceneTree

# Crystal grades, saved skill checks and the skill and medicine pickers from
# ktmcore gameplay/spells against the GDScript automation helpers.
const Automation = preload("res://src/game/automation.gd")
const AutomationOld = preload("../out/baseline/game/automation.gd")
const RUNS := 600

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("automation %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 183
	for id in range(170,410):
		for minimum in [0,1,6,12,13]:
			expect(Automation.crystal_allowed(id,minimum),AutomationOld.script_crystal_allowed(id,minimum),"crystal")
		expect(Automation.crystal_level(id),AutomationOld.script_crystal_level(id),"crystal level")
	for run in RUNS:
		var skills := {}
		for id in range(1,15):
			if rng.randi_range(0,5):
				skills[str(id)] = {"ID":id,"Type":[1,2,3,5][rng.randi_range(0,3)],"IsArua":rng.randi_range(0,4)==0,
					"WeaponLimit":[0,0,11,12][rng.randi_range(0,3)],"FactionID":[0,0,1][rng.randi_range(0,2)],
					"SubID":[0,1][rng.randi_range(0,1)],"Name":"Chiêu %d"%id,"Icon":"s%d"%(id%3)}
		var learned = null
		if rng.randi_range(0,9):
			learned = []
			for id in range(1,16):
				if rng.randi_range(0,2):
					learned.append({2:id,3:rng.randi_range(0,2),6:[0,0,255][rng.randi_range(0,2)]})
		var ids = null
		if rng.randi_range(0,9):
			ids = []
			for i in rng.randi_range(0,8):
				ids.append(rng.randi_range(-1,16))
		expect(Automation.selections(ids,learned,skills),AutomationOld.script_selections(ids,learned,skills),"selections")
		expect(Automation.applied(ids,skills),AutomationOld.script_applied(ids,skills),"applied")
		var items := {}
		for id in range(100,112):
			var item := {"Name":"Thuốc %d"%id,"IconBundleDir":"b","Icon":"i%d"%(id%2)}
			if rng.randi_range(0,3):
				var stats := []
				for name in ["lifepotion_v","manapotion_v","other"]:
					if rng.randi_range(0,1):
						stats.append({"MagicName":name,"Value":5})
				item.MedicineProp = stats
			items[str(id)] = item
		var bag := []
		for i in rng.randi_range(0,8):
			bag.append({1:500+i,2:rng.randi_range(98,113),9:rng.randi_range(0,2)})
		var config := {}
		if rng.randi_range(0,2):
			config = {1:{11:[rng.randi_range(0,15),rng.randi_range(0,15)] if rng.randi_range(0,3) else null,
				12:rng.randi_range(99,112),13:rng.randi_range(99,112)},3:{4:ids}}
		var weapon:Dictionary = [{},{"Category":12},{"Name":"x"}][rng.randi_range(0,2)]
		var faction := rng.randi_range(0,1)
		var route := rng.randi_range(0,1)
		var icons := {"s0":[0],"s1":[1]}
		var sheets := {"b/i0":[5]}
		expect(Automation.choices(learned,skills,icons,weapon,faction,route,items,bag,sheets,config),
			AutomationOld.script_choices(learned,skills,icons,weapon,faction,route,items,bag,sheets,config),"choices")
	if failures:
		print("FAIL automation %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS automation %s %d checks"%[mode,checks])
	quit()
