extends RefCounted
class Entry:
	var point:Vector2
	var parent:Entry
	var g := 0
	var h := 0

	func _init(value:Vector2,previous:Entry=null):
		point = value
		parent = previous

	func copy() -> Entry:
		var other := Entry.new(point,parent)
		other.g = g
		other.h = h
		return other

	func cost() -> int:
		return ((g+h)<<32)>>32

	func label() -> String:
		return "(%d, %d) - H = %d, G = %d, F = %d"%[point.x,point.y,h,g,cost()]

const STEPS := [Vector2(-1,-1),Vector2.LEFT,Vector2(-1,1),Vector2.DOWN,Vector2.ONE,Vector2.RIGHT,Vector2(1,-1),Vector2.UP]
var blocked := {}
var bounds := Rect2()
var walls := []
var directions := []
var has_directions := false
var has_matrix := false
var fault := ""

func configure(area:Rect2i,steps:Array,obstructions:Array):
	bounds = Rect2(area)
	directions = steps
	has_directions = true
	replace_walls(obstructions)

func replace_walls(obstructions:Array):
	walls = obstructions
	has_matrix = true
	blocked.clear()
	for point in walls:
		if bounds.has_point(Vector2(point)):
			blocked[Vector2i(point)] = true

func dispose():
	fault = ""
	walls.clear()
	# A missing direction list interrupts disposal before the matrix reset.
	if not has_directions:
		fault = "uninitialized"
		return
	directions.clear()
	has_matrix = false
	blocked.clear()

func free_cell(p:Vector2) -> bool:
	return bounds.has_point(p) and not blocked.has(Vector2i(p))

func closest(target:Vector2):
	if free_cell(target):
		return target
	# The reference checks float bounds but marks integer cells, even
	# outside the matrix. A coordinate between -1 and 0 marks cell 0.
	var seen := {}
	var queued := {target:true}
	var queue := [target]
	var index := 0
	var extent := (target-bounds.position).abs().max((target-bounds.end).abs())
	while index<queue.size():
		var cell:Vector2 = queue[index]
		index += 1
		for step in STEPS:
			var next:Vector2 = cell+step
			var key := Vector2i(next)
			if not seen.has(key) and free_cell(next):
				return next
			seen[key] = true
			# Revisiting identical positions cannot change their neighbors.
			var distance := (target-next).abs()
			if not queued.has(next) and distance.x<=extent.x and distance.y<=extent.y:
				queued[next] = true
				queue.append(next)
	return null

func score(a:Vector2,b:Vector2) -> int:
	var d := (Vector2i(a)-Vector2i(b)).abs()
	return ((mini(d.x,d.y)*10+absi(d.x-d.y)*14)<<32)>>32

# Vector comparisons use the engine's squared distance tolerance. Markup
# and obstruction keys still use truncated integer cell coordinates.
static func same_point(a:Vector2,b:Vector2) -> bool:
	return a.distance_squared_to(b)<Vector2(0.00001,0).length_squared()

func path(start:Vector2,end:Vector2) -> Array:
	fault = ""
	if bounds.has_point(start) and not has_matrix:
		fault = "uninitialized"
		return []
	if not free_cell(start):
		return []
	var goal = closest(end)
	if goal==null:
		return []
	if not has_directions:
		fault = "uninitialized"
		return []
	var visited := {Vector2i(start):true}
	var first := Entry.new(start)
	first.h = score(goal,start)
	var queue:Array[Entry] = [first]
	while not queue.is_empty():
		var current := queue[0]
		var p := current.point
		for direction in directions:
			var next := p+Vector2(direction)
			var key := Vector2i(next)
			if visited.has(key) or not free_cell(next):
				continue
			var delta := next-p
			if same_point(delta.abs(),Vector2.ONE):
				if not free_cell(p+Vector2(signf(delta.x),0)) or not free_cell(p+Vector2(0,signf(delta.y))):
					continue
			var entry := Entry.new(next,current)
			entry.g = score(next,start)
			entry.h = score(next,goal)
			visited[key] = true
			# The reference compares one parent, without bubbling to the root.
			var parent := queue.size()>>1
			queue.append(entry)
			if entry.cost()<queue[parent].cost():
				queue[-1] = queue[parent].copy()
				queue[parent] = entry
			if same_point(next,goal):
				var route := [[next.x,next.y]]
				while not same_point(entry.point,start):
					entry = entry.parent
					route.append([entry.point.x,entry.point.y])
				route.reverse()
				return route
		queue.pop_front()
	return []

func boundary(i:int) -> Array:
	var dx := 1 if (i&1)==0 else -1
	var dy := 1 if (i&2)==0 else -1
	var offset := Vector2((i/4%32)*0.000001,0).x
	configure(Rect2i(0,0,5,5),[Vector2.RIGHT],[])
	var near := path(Vector2.ZERO,Vector2(1,offset))
	var start := Vector2(2,2)
	var step := Vector2(dx+offset,dy)
	configure(Rect2i(0,0,5,5),[step],[Vector2(2+dx,2)])
	return [near.size(),path(start,start+step).size()]

func verify_node(row:Dictionary):
	var source := Entry.new(Vector2(row.source.x,row.source.y))
	var point := Entry.new(Vector2(row.target.x,row.target.y),source)
	point.g = score(point.point,source.point)
	point.h = int(row.h)
	assert(point.g==row.distance)
	var copy := point.copy()
	point.g = -1
	assert(copy!=point and copy.parent==source)
	assert(copy.label()==row.label,str([row,copy.label()]))

func attempt() -> String:
	var route := path(Vector2.ZERO,Vector2(2,0))
	return fault if fault else str(route.size())

func verify_matrix(expected:Array):
	bounds = Rect2(0,0,3,3)
	var actual := [attempt()]
	replace_walls([])
	actual.append(attempt())
	configure(Rect2i(0,0,3,3),[Vector2.RIGHT],[])
	actual.append(attempt())
	dispose()
	actual.append(attempt())
	replace_walls([])
	actual.append(attempt())
	directions.append(Vector2.RIGHT)
	actual.append(attempt())
	var partial = get_script().new()
	partial.bounds = bounds
	partial.replace_walls([Vector2.RIGHT])
	partial.dispose()
	actual.append(partial.fault if partial.fault else "disposed")
	actual.append(str(partial.walls.size()))
	partial.directions = [Vector2.RIGHT]
	partial.has_directions = true
	actual.append(partial.attempt())
	partial.replace_walls([])
	actual.append(partial.attempt())
	partial.dispose()
	partial.dispose()
	actual.append(partial.attempt())
	assert(actual==expected,str([actual,expected]))
	# Keep this guard outside the unbounded reference search. A negative
	# fraction marks the only valid cell before the queue reaches it.
	configure(Rect2i(0,0,1,1),STEPS.duplicate(),[])
	assert(closest(Vector2(-0.25,-0.25))==null)
	assert(path(Vector2.ZERO,Vector2(-0.25,-0.25)).is_empty())
	assert(closest(Vector2(-1,-1))==Vector2.ZERO)
