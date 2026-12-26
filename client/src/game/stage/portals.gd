extends RefCounted

var scene_core := KtmSceneMotion.new()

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
	selected = scene_core.reset_gates(playing,points,maps,now)
	if not playing:
		return
	active.assign(selected)
	for point in active:
		var visual:Dictionary = idle.pop_front() if idle else {}
		init_visual(visual)
		units.append([point[0],"portal",point[1],point[2],point[3],0,false,visual])

func tick(now:int,zones:PackedByteArray,side:int):
	if units.is_empty():
		return
	var states:Array = scene_core.tick_gates(now,zones,side)
	for i in units.size():
		var visual:Dictionary = units[i][7]
		visual.phase = states[i][0]
		visual.depth = states[i][1]
		visual.tint = Color(1,1,1,states[i][2])
