extends RefCounted

const Core = preload("res://game/world/core_spatial.gd")
var scene_core := Core.scene()

# The sprite, map icon and proximity test must refer to the same live gates.
const INITIAL := 3
const LIMIT := 10
var idle:Array[Dictionary] = []
var active := []
var units := []
var started := 0
var next_sample := 0

func _init():
	for i in INITIAL:
		idle.append({})

static func init_visual(visual:Dictionary):
	visual.depth = 0.0
	visual.tint = Color.WHITE
	visual.phase = -1.0

func reset(playing:bool,points:Array,maps,now:int):
	# Gates return through scene teardown, independently of creature cleanup.
	for row in units:
		idle.append(row[7])
		row[7] = null
	active.clear()
	units.clear()
	started = now
	next_sample = now+200
	var selected := []
	if scene_core:
		selected = scene_core.reset_gates(playing,points,maps,now)
	if not playing:
		return
	if Core.mode=="native" and scene_core:
		active.assign(selected)
	else:
		select_points(points,maps)
		if scene_core:
			Core.check("active portals",selected,active)
	for point in active:
		var visual:Dictionary = idle.pop_front() if idle else {}
		init_visual(visual)
		units.append([point[0],"portal",point[1],point[2],point[3],0,false,visual])

func select_points(points:Array,maps):
	for point in points:
		if int(point[0])==-1 or (maps!=null and not maps.has(str(int(point[4])))):
			continue
		if active.size()>=LIMIT:
			break
		active.append(point)

func tick(now:int,zones:PackedByteArray,side:int):
	if units.is_empty():
		return
	if scene_core:
		var states:Array = scene_core.tick_gates(now,zones,side)
		if Core.mode=="native":
			for i in units.size():
				var visual:Dictionary = units[i][7]
				visual.phase = states[i][0]
				visual.depth = states[i][1]
				visual.tint = Color(1,1,1,states[i][2])
			return
		script_tick(now,zones,side)
		for i in units.size():
			var visual:Dictionary = units[i][7]
			Core.check("portal phase",states[i],[visual.phase,float(visual.depth),visual.tint.a])
		return
	script_tick(now,zones,side)

func script_tick(now:int,zones:PackedByteArray,side:int):
	var phase := posmod(now-started,1000)/1000.0
	var sample := now>=next_sample
	if sample:
		next_sample = now+200
	for row in units:
		var visual:Dictionary = row[7]
		visual.phase = phase
		if sample:
			visual.depth = row[4]
		if not sample or side<=0 or zones.size()!=side*side:
			continue
		var cell := Vector2i(Vector2(row[3],row[4])/20.0)
		if Rect2i(0,0,side,side).has_point(cell):
			# The upper bits identify areas for pathfinding. Only bit zero controls opacity.
			visual.tint = Color(1,1,1,0.5) if zones[cell.x*side+cell.y]&1 else Color.WHITE
