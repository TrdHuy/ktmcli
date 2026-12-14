extends RefCounted

signal visit(event:Array)
const STEPS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,
	Vector2i(1,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(-1,-1)]
var heap := []
var history := []
var stopped := true
var cancelled := false
var formula := 1
var diagonal := true
var estimate := 2
var penalty := false
var reopen := false
var heavy := false
var tie := false
var limit := 2000
var trace := false
var trace_path := false

func cancel():
	cancelled = true

func add(row:Array) -> int:
	var i := heap.size()
	heap.append(row)
	while i>0:
		var parent := (i-1)>>1
		if heap[parent][2]<=row[2]:
			break
		heap[i] = heap[parent]
		i = parent
	heap[i] = row
	return i

func replace(index:int,total:int):
	heap[index][2] = total
	while index>0:
		var parent := (index-1)>>1
		if heap[parent][2]<=total:
			break
		exchange(index,parent)
		index = parent
	while index*2+1<heap.size():
		var child := index*2+1
		if child+1<heap.size() and heap[child+1][2]<heap[child][2]:
			child+=1
		if heap[child][2]>=total:
			break
		exchange(child,index)
		index = child

func exchange(a:int,b:int):
	var temp = heap[a]
	heap[a] = heap[b]
	heap[b] = temp

func remove_equal(total:int):
	# RemoveLocation deletes the last equal key without rebalancing.
	for i in range(heap.size()-1,-1,-1):
		if heap[i][2]==total:
			heap.remove_at(i)
			return

func peek():
	return heap[0] if not heap.is_empty() else null

func remove_best() -> Array:
	var result:Array = heap[0]
	var last:Array = heap.pop_back()
	if heap.is_empty():
		return result
	var index := 0
	while index*2+1<heap.size():
		var child := index*2+1
		if child+1<heap.size() and heap[child+1][2]<heap[child][2]:
			child+=1
		if heap[child][2]>=last[2]:
			break
		heap[index] = heap[child]
		index = child
	heap[index] = last
	return result

func heuristic(offset:Vector2i) -> int:
	var d := offset.abs()
	match formula:
		2: return estimate*maxi(d.x,d.y)
		4: return int(estimate*sqrt(d.length_squared()))
		5: return estimate*d.length_squared()
		6: return estimate*(maxi(d.x,d.y)+d.x+d.y)
	return estimate*(d.x+d.y)

func skip(rows:Array,point:Vector2i,cost:int,any_match:bool) -> bool:
	for row in rows:
		if row[0]==point:
			return any_match or row[1]<=cost
	return false

func report(code:int,source:Vector2i,point:Vector2i,total:=-1,distance:=-1):
	if trace_path if code==32 else trace:
		visit.emit([source.x,source.y,point.x,point.y,code,total,distance])

func find(grid:Array,start:Vector2i,goal:Vector2i):
	history.clear()
	heap.clear()
	stopped = false
	cancelled = false
	report(1,Vector2i.ZERO,start)
	report(2,Vector2i.ZERO,goal)
	add([start,0,estimate,start])
	# The reference treats the upper bound as exclusive.
	var bounds := Rect2i(0,0,grid.size()-1,grid[0].size()-1)
	while not heap.is_empty() and not cancelled:
		var row := remove_best()
		var here:Vector2i = row[0]
		report(16,Vector2i.ZERO,here)
		if here==goal:
			history.append(row)
			var path := []
			for index in range(history.size()-1,-1,-1):
				var previous:Array = history[index]
				if index==history.size()-1 or row[3]==previous[0]:
					report(32,row[0],previous[0],previous[2],previous[1])
					row = previous
					path.push_front([row[0].x,row[0].y,row[1],row[2],row[3].x,row[3].y])
			stopped = true
			return path
		if history.size()>limit:
			break
		for i in (8 if diagonal else 4):
			var step:Vector2i = STEPS[i]
			var point := here+step
			if not bounds.has_point(point):
				continue
			var weight := int(grid[point.x][point.y])
			if weight==0:
				continue
			var cost := int(row[1])+int(weight*2.41 if heavy and i>=4 else weight)
			if penalty:
				if (step.x!=0 and here.x==row[3].x) or (step.y!=0 and here.x!=row[3].x):
					cost+=20
			if skip(heap,point,cost,false) or skip(history,point,cost,reopen):
				continue
			var score := cost+heuristic(point-goal)
			if tie:
				var a := here-goal
				var b := start-goal
				score+=int(absi(a.x*b.y-b.x*a.y)*0.001)
			report(4,here,point,score,cost)
			add([point,cost,score,here])
		history.append(row)
		report(8,Vector2i.ZERO,here,row[2],row[1])
	stopped = true
	return null

static func smooth(path):
	# The reference computes the direction into a struct passed by value.
	if path==null or path.size()<3:
		return path
	return [path.front(),path.back()]
