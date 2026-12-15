extends RefCounted
const STEPS := [Vector2i(-1,-1),Vector2i.LEFT,Vector2i(-1,1),Vector2i.DOWN,Vector2i.ONE,Vector2i.RIGHT,Vector2i(1,-1),Vector2i.UP]
var blocked := {}
var bounds := Rect2i()
var walls := []
var directions := []

func configure(area:Rect2i,steps:Array,obstructions:Array):
	bounds = area
	directions = steps
	replace_walls(obstructions)

func replace_walls(obstructions:Array):
	walls = obstructions
	blocked.clear()
	for point in walls:
		if bounds.has_point(point):
			blocked[point] = true

func dispose():
	walls.clear()
	directions.clear()
	blocked.clear()

func free_cell(p:Vector2i) -> bool:
	return bounds.has_point(p) and not blocked.has(p)

func closest(target:Vector2i,start:Vector2i):
	if free_cell(target):
		return target
	# Search across the map boundary too. A valid start guarantees a
	# free cell within this many eight-way steps, so stop at that radius.
	var delta := (target-start).abs()
	var radius := maxi(delta.x,delta.y)
	var seen := {target:true}
	var queue := [target]
	var index := 0
	while index<queue.size():
		var cell:Vector2i = queue[index]
		index += 1
		for step in STEPS:
			var next:Vector2i = cell+step
			if seen.has(next):
				continue
			if free_cell(next):
				return next
			seen[next] = true
			var distance := (target-next).abs()
			if maxi(distance.x,distance.y)<radius:
				queue.append(next)
	return null

func score(p:Vector2i) -> int:
	var d := p.abs()
	return mini(d.x,d.y)*10+absi(d.x-d.y)*14

func path(start:Vector2i,end:Vector2i) -> Array:
	if not free_cell(start):
		return []
	var goal = closest(end,start)
	if goal==null:
		return []
	var visited := {start:start}
	var queue := [start]
	var cost := {start:score(goal-start)}
	while not queue.is_empty():
		var p:Vector2i = queue[0]
		for step in directions:
			var next:Vector2i = p+step
			if visited.has(next) or not free_cell(next):
				continue
			if abs(step.x)==1 and abs(step.y)==1 and (not free_cell(Vector2i(p.x,next.y)) or not free_cell(Vector2i(next.x,p.y))):
				continue
			visited[next] = p
			if next==goal:
				var route := [[next.x,next.y]]
				while next!=start:
					next = visited[next]
					route.append([next.x,next.y])
				route.reverse()
				return route
			cost[next] = score(next-start)+score(next-goal)
			var parent := queue.size()>>1
			queue.append(next)
			if cost[next]<cost[queue[parent]]:
				queue[-1] = queue[parent]
				queue[parent] = next
		queue.pop_front()
	return []
