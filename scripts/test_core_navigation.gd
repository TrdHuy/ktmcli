extends SceneTree

const Graph = preload("res://src/game/world/graph.gd")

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
		assert(terrain.route(a,b)==flat.script_route(a,b))
	assert(terrain.route(Vector2i(-1,3),Vector2i.ZERO).is_empty())
	assert(terrain.route(Vector2i.ZERO,Vector2i(32,0)).is_empty())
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
