extends SceneTree
const Coordinates = preload("res://src/game/world/coordinates.gd")
const CoordinatesOld = preload("../out/baseline/game/world/coordinates.gd")
const Geometry = preload("res://src/game/geometry.gd")
const GeometryOld = preload("../out/baseline/game/geometry.gd")
const Points = preload("res://src/game/world/map_points.gd")
const Follow = preload("res://src/game/world/follow.gd")

func _initialize():
	preload("res://tests/portals.gd").run(preload("res://src/game/actors/portals.gd").new())
	preload("res://tests/follow.gd").run(Follow.new(),preload("res://src/game/actors/selection.gd"))
	for point in [Vector2.ZERO,Vector2(-1.5,2.5),Vector2(0.5,-0.5),Vector2(3.7,-4.2),Vector2.INF,Vector2(2147483648.0,0)]:
		assert(Coordinates.truncate(point)==CoordinatesOld.script_truncate(point))
		assert(Coordinates.ceiling(point)==CoordinatesOld.script_ceiling(point))
		assert(Coordinates.nearest(point)==CoordinatesOld.script_nearest(point))
	for i in range(-360,1801):
		var angle := i/4.0
		assert(Geometry.octant(angle)==GeometryOld.script_octant(angle))
		assert(Geometry.sector(angle)==GeometryOld.script_sector(angle))
		var target := Vector2(156,12).rotated(deg_to_rad(angle))
		var hero := Vector2(240,400)
		assert(Coordinates.approach(hero,target)==CoordinatesOld.script_approach(hero,target))
	for start in range(-1,17):
		for end in range(-1,9):
			assert(Geometry.turn_steps(start,end)==GeometryOld.script_turn_steps(start,end))
		for steps in [8,16]:
			assert(Geometry.axis(start,steps)==GeometryOld.script_axis(start,steps))
	var doc := {"npc":[[1,"A",20,30],[1.0,"B",40,50]],"monster":[[1,"C",8,7]]}
	var points := Points.indexed(doc)
	assert(points.npc==doc.npc and points.positions_by_id.npc=={1:Vector2(40,50)})
	assert(Points.positions(points,"monster")=={1:Vector2(8,7)} and Points.positions(points,"gather")=={})
	check_motion()
	print("PASS spatial ","native")
	quit()

func check_motion():
	const Motion = preload("res://src/game/motion.gd")
	const MotionOld = preload("../out/baseline/game/motion.gd")
	var actor := Motion.new()
	var oracle := MotionOld.new()
	var now := 0
	for angle in [0.0,11.25,45.0,123.719,123.72,123.74,123.75,180.0,270.0,348.75]:
		assert(Motion.sector(angle)==MotionOld.script_sector(angle))
		var step := Vector2.RIGHT.rotated(deg_to_rad(angle))
		assert(Motion.heading(step)==MotionOld.script_heading(step))
		for locked in [false,true]:
			for delay in [0,199,1,999,1,1000]:
				now += delay
				assert(actor.sample(step,now,locked)==oracle.script_sample(step,now,locked))
				assert([actor.last,actor.previous,actor.held,actor.facing]==[oracle.last,oracle.previous,oracle.held,oracle.facing])
		assert(actor.sample(Vector2.ZERO,now)==-2 and oracle.script_sample(Vector2.ZERO,now,false)==-2)
		assert(actor.sample(Vector2.ZERO,now)==-1)
		for speed in range(32):
			assert(Motion.cycle_ms(speed)==MotionOld.script_cycle_ms(speed))
			for walk in [false,true]:
				assert(Motion.follow_point(Vector2.ZERO,step*500,speed,walk)==MotionOld.script_follow_point(Vector2.ZERO,step*500,speed,walk))
	for current in [0,49,50,51,59,60,1000]:
		assert(Motion.should_walk(current,1000)==MotionOld.script_should_walk(current,1000))
