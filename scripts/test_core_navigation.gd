extends SceneTree

const Graph = preload("res://tests/graph.gd")

const GraphOld = preload("../out/baseline/game/world/graph.gd")
const Terrain = preload("res://src/game/world/terrain.gd")

func _initialize():
	var mode := "native"
	var random := RandomNumberGenerator.new()
	random.seed = 83902
	for trial in 150:
		var graph := Graph.new()
		var baseline := GraphOld.new()
		baseline.bridge = null
		for step in 30:
			var a := random.randi_range(0,9)
			var b := random.randi_range(0,9)
			var cost := random.randi_range(0,12)
			graph.add(a,b,cost)
			baseline.add(a,b,cost)
		for goals in [[],[8],[9,4,1],[11,12]]:
			for linear in [true,false]:
				assert(graph.path(0,goals,linear)==baseline.script_path(0,goals,linear))
	var terrain := Terrain.new()
	var flat = preload("../out/baseline/game/world/terrain.gd").new()
	flat.side = 32
	terrain.side = 32
	terrain.mask.resize(1024)
	for trial in 200:
		for i in terrain.mask.size():
			terrain.mask[i] = random.randi_range(0,4)
		var a := Vector2i(trial%32,31)
		var b := Vector2i(31,trial%32)
		flat.mask = terrain.mask
		# Đường mới đi tới được đúng những chỗ đường cũ tới được. Các điểm ở giữa khác có chủ ý: đường cũ nối góc
		# ô nên cắt qua tường (KiemTheMobile#401), test_wall_route.gd kiểm phần này.
		var ends := [Vector2(a*20),Vector2(b*20)]
		var path:Array = terrain.route(ends[0],ends[1])
		assert(path.is_empty()==flat.script_route(a,b).is_empty())
		assert(path.is_empty() or [path[0],path[-1]]==ends)
	assert(terrain.route(Vector2(-20,60),Vector2.ZERO).is_empty())
	assert(terrain.route(Vector2.ZERO,Vector2(640,0)).is_empty())
	# The walk mask rule is one ktmcore call for the scene and the queries.
	for view in [terrain,flat]:
		view.extent = Vector2i(20,28)
	for trial in 4000:
		var point := Vector2(random.randf_range(-40,440),random.randf_range(-40,600))
		if trial%4==0:
			point = Vector2(random.randi_range(-1,21),random.randi_range(-1,29))*20-Vector2(0.01,0)*random.randi_range(0,1)
		assert(terrain.walkable(point)==flat.walkable(point),str(point))
	assert(not terrain.walkable(Vector2(NAN,5)) and not terrain.walkable(Vector2.INF))
	terrain.free()
	flat.free()
	print("PASS 1200 graph paths and 202 grid paths ",mode)
	quit()
