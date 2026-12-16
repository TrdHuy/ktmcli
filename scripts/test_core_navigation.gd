extends SceneTree

const Graph = preload("res://game/world/graph.gd")
const Terrain = preload("res://game/world/terrain.gd")

func _initialize():
	var mode := str(ProjectSettings.get_setting("ktmcore/navigation","script"))
	assert(mode in ["compare","native"])
	var random := RandomNumberGenerator.new()
	random.seed = 83902
	for trial in 150:
		var graph := Graph.new()
		var baseline := Graph.new()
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
	terrain.side = 32
	terrain.mask.resize(1024)
	for trial in 200:
		for i in terrain.mask.size():
			terrain.mask[i] = random.randi_range(0,4)
		var a := Vector2i(trial%32,31)
		var b := Vector2i(31,trial%32)
		assert(terrain.route(a,b)==terrain.script_route(a,b))
	assert(terrain.route(Vector2i(-1,3),Vector2i.ZERO).is_empty())
	assert(terrain.route(Vector2i.ZERO,Vector2i(32,0)).is_empty())
	terrain.free()
	print("PASS 1200 graph paths and 202 grid paths ",mode)
	quit()
