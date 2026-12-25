extends SceneTree

# Scene object order from ktmcore state/scene_objects against the GDScript
# registry: slot reuse, bound tables changed by their owner, per-frame turns
# with the one and five budgets, and family filters with null rows.
const Registry = preload("res://src/game/actors/scene_objects.gd")
const RegistryOld = preload("../out/baseline/game/actors/scene_objects.gd")
const RUNS := 80
const STEPS := 300

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("scene objects %s: %s != %s"%[label,actual,expected])

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 5050
	for run in RUNS:
		var tested := Registry.Cursor.new()
		var plain := RegistryOld.Cursor.new()
		plain.slots.mirror = null
		expect(tested.slots.mirror!=null,mode!="script","mirror")
		var bound := rng.randi_range(0,1)==1
		tested.slots.bound = bound
		plain.slots.bound = bound
		var rows := {}
		var limit:int = [1,5][rng.randi_range(0,1)]
		for step in STEPS:
			var id := rng.randi_range(1,14)
			match rng.randi_range(0,7):
				0,1:
					tested.slots.add(id)
					plain.slots.add(id)
					rows[id] = {}
				2:
					tested.slots.remove(id)
					plain.slots.remove(id)
					rows.erase(id)
				3:
					# The owner changes a bound table without telling the slots.
					if rng.randi_range(0,1):
						rows[id] = {}
					else:
						rows.erase(id)
				4:
					var view := rows.duplicate()
					expect(tested.slots.ordered(view),plain.slots.ordered(view.duplicate()),"ordered")
				5:
					if rng.randi_range(0,30)==0:
						tested.slots.clear()
						plain.slots.clear()
						rows.clear()
				_:
					expect(tested.turn_ids(limit),plain.turn_ids(limit),"turns %d"%limit)
			expect(tested.slots.positions.keys(),plain.slots.positions.keys(),"positions")
		for i in 40:
			var table := {}
			for j in rng.randi_range(0,8):
				table[rng.randi_range(1,12)] = null if rng.randi_range(0,4)==0 else {"id":j}
			var kind:int = rng.randi_range(0,9)
			var family:int = rng.randi_range(0,4)
			var order = null
			if rng.randi_range(0,1):
				order = table.keys()
				order.shuffle()
				order.append(99)
				order.insert(0,null)
			var only := rng.randi_range(0,1)==1
			expect(Registry.matches(kind,family,table,order,only),RegistryOld.script_matches(kind,family,table,order,only),"matches")
	if failures:
		print("FAIL scene_objects %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS scene_objects %s %d checks"%[mode,checks])
	quit()
