extends SceneTree
const Core = preload("res://game/world/core_spatial.gd")
const Coordinates = preload("res://game/world/coordinates.gd")
const Geometry = preload("res://game/geometry.gd")
const Points = preload("res://game/world/map_points.gd")
const Follow = preload("res://game/world/follow.gd")

func _initialize():
	if Core.mode!="script":
		assert(Core.bridge())
	preload("res://tests/follow.gd").run(Follow.new(),preload("res://game/actors/selection.gd"))
	for point in [Vector2.ZERO,Vector2(-1.5,2.5),Vector2(0.5,-0.5),Vector2(3.7,-4.2),Vector2.INF,Vector2(2147483648.0,0)]:
		assert(Coordinates.truncate(point)==Coordinates.script_truncate(point))
		assert(Coordinates.ceiling(point)==Coordinates.script_ceiling(point))
		assert(Coordinates.nearest(point)==Coordinates.script_nearest(point))
	for i in range(-360,1801):
		var angle := i/4.0
		assert(Geometry.octant(angle)==Geometry.script_octant(angle))
		assert(Geometry.sector(angle)==Geometry.script_sector(angle))
		var target := Vector2(156,12).rotated(deg_to_rad(angle))
		var hero := Vector2(240,400)
		assert(Coordinates.approach(hero,target)==Coordinates.script_approach(hero,target))
	for start in range(-1,17):
		for end in range(-1,9):
			assert(Geometry.turn_steps(start,end)==Geometry.script_turn_steps(start,end))
		for steps in [8,16]:
			assert(Geometry.axis(start,steps)==Geometry.script_axis(start,steps))
	var doc := {"npc":[[1,"A",20,30],[1.0,"B",40,50]],"monster":[[1,"C",8,7]]}
	var points := Points.indexed(doc)
	assert(points.npc==doc.npc and points.positions_by_id.npc=={1:Vector2(40,50)})
	assert(Points.positions(points,"monster")=={1:Vector2(8,7)} and Points.positions(points,"gather")=={})
	print("PASS spatial ",Core.mode)
	quit()
