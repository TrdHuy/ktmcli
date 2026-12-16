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
			var delta := (next-p).abs()
			if delta==Vector2.ONE and (not free_cell(Vector2(p.x,next.y)) or not free_cell(Vector2(next.x,p.y))):
				continue
			visited[key] = p
			if next==goal:
				var route := [[next.x,next.y]]
				while next!=start:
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
