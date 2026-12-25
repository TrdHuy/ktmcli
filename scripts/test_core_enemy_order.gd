extends SceneTree

# Target list order from ktmcore gameplay/targeting against the GDScript
# List.Sort model: short and long lists, truncated ties and repeated values.
const EnemyOrder = preload("res://src/game/enemy_order.gd")
const EnemyOrderOld = preload("../out/baseline/game/enemy_order.gd")
const RUNS := 4000

var mode := "native"
var checks := 0
var failures := 0

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1616
	for run in RUNS:
		var rows := []
		var size := rng.randi_range(0,60)
		var spread:float = [3.0,20.0,800.0][rng.randi_range(0,2)]
		for i in size:
			var distance:float = snappedf(rng.randf_range(0,spread),[0.0,0.25,0.5][rng.randi_range(0,2)]) if rng.randi_range(0,1) \
				else Vector2(rng.randf_range(-spread,spread),rng.randf_range(-spread,spread)).length()
			rows.append({"id":i,"distance":distance})
		var tested := rows.duplicate()
		var plain := rows.duplicate()
		EnemyOrder.sort(tested)
		EnemyOrderOld.script_sort(plain)
		checks += 1
		if tested!=plain:
			failures += 1
			if failures<=5:
				push_error("enemy order %d: %s != %s"%[size,tested.map(func(r): return r.id),plain.map(func(r): return r.id)])
	if failures:
		print("FAIL enemy_order %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS enemy_order %s %d checks"%[mode,checks])
	quit()
