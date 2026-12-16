extends RefCounted
const STEPS := [Vector2(-1,-1),Vector2.LEFT,Vector2(-1,1),Vector2.DOWN,Vector2.ONE,Vector2.RIGHT,Vector2(1,-1),Vector2.UP]
var blocked := {}
var bounds := Rect2()
var walls := []
var directions := []

func configure(area:Rect2i,steps:Array,obstructions:Array):
	bounds = Rect2(area)
	directions = steps
	replace_walls(obstructions)

func replace_walls(obstructions:Array):
	walls = obstructions
	blocked.clear()
	for point in walls:
		if bounds.has_point(Vector2(point)):
			blocked[Vector2i(point)] = true

func dispose():
	walls.clear()
	directions.clear()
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
	return mini(d.x,d.y)*10+absi(d.x-d.y)*14

# Vector comparisons use the engine's squared distance tolerance. Markup
# and obstruction keys still use truncated integer cell coordinates.
static func same_point(a:Vector2,b:Vector2) -> bool:
	return a.distance_squared_to(b)<Vector2(0.00001,0).length_squared()

func path(start:Vector2,end:Vector2) -> Array:
	if not free_cell(start):
		return []
	var goal = closest(end)
	if goal==null:
		return []
	var visited := {Vector2i(start):start}
	var queue := [start]
	var cost := {start:score(goal,start)}
	while not queue.is_empty():
		var p:Vector2 = queue[0]
		for direction in directions:
			var next := p+Vector2(direction)
			var key := Vector2i(next)
			if visited.has(key) or not free_cell(next):
				continue
			var delta := next-p
			if same_point(delta.abs(),Vector2.ONE):
				if not free_cell(p+Vector2(signf(delta.x),0)) or not free_cell(p+Vector2(0,signf(delta.y))):
					continue
			visited[key] = p
			if same_point(next,goal):
				var route := [[next.x,next.y]]
				while not same_point(next,start):
					next = visited[Vector2i(next)]
					route.append([next.x,next.y])
				route.reverse()
				return route
			cost[next] = score(next,start)+score(next,goal)
			var parent := queue.size()>>1
			queue.append(next)
			if cost[next]<cost[queue[parent]]:
				queue[-1] = queue[parent]
				queue[parent] = next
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
