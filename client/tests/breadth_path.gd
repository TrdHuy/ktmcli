extends RefCounted
const STEPS := [Vector2i(-1,-1),Vector2i.LEFT,Vector2i(-1,1),Vector2i.DOWN,Vector2i.ONE,Vector2i.RIGHT,Vector2i(1,-1),Vector2i.UP]
var blocked := {}
var bounds := Rect2i()

func free_cell(p:Vector2i) -> bool:
	return bounds.has_point(p) and not blocked.has(p)

func closest(target:Vector2i):
	if free_cell(target):
		return target
	var seen := {target:true}
	var queue := []
	queue.append(target)
	while queue.size()>0:
		var cell:Vector2i = queue.pop_front()
		for step in STEPS:
			var next:Vector2i = cell+step
			if seen.has(next):
				continue
			if free_cell(next):
				return next
			if bounds.has_point(next):
				seen[next] = true
				queue.append(next)
	return null

func score(p:Vector2i) -> int:
	var d := p.abs()
	return mini(d.x,d.y)*10+absi(d.x-d.y)*14

func path(start:Vector2i,end:Vector2i,steps:Array) -> Array:
	if not free_cell(start):
		return []
	var goal = closest(end)
	if goal==null:
		return []
	var visited := {start:start}
	var queue := [start]
	var cost := {start:score(goal-start)}
	while not queue.is_empty():
		var p:Vector2i = queue[0]
		for step in steps:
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
