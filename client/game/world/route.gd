extends RefCounted

# The standalone search and the scene use different defaults.
const STEPS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,
	Vector2i(1,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(-1,-1)]
var cells:PackedByteArray
var side:int
var frontier:Array[Vector2i] = []
var score := {}
var diagonal := true
var heavy := false
var turns := false
var reopen := true
var estimate := 2
var formula := 3
var tie := false
var limit := 2000
var penalty := PackedInt32Array()
var maximum := 0
var enabled := false
var debug_steps := false
var debug_path := false
var stopped := true
var cancelled := false
signal visit(event:Array)

func cancel():
	cancelled = true

func report(kind:int,source:Vector2i,point:Vector2i,total:=-1,cost_so_far:=-1):
	visit.emit([source.x,source.y,point.x,point.y,kind,total,cost_so_far])

func heuristic(cell:Vector2i,goal:Vector2i,delta:Vector2i) -> int:
	match formula:
		2: return estimate*maxi(delta.x,delta.y)
		4:
			# The fast implementation uses the row for both terms.
			var x := cell.y-goal.x
			return int(estimate*sqrt(x*x+delta.y*delta.y))
		5: return estimate*delta.length_squared()
		6: return estimate*(maxi(delta.x,delta.y)+delta.x+delta.y)
	return estimate*(delta.x+delta.y)

func _init(grid:PackedByteArray,width:int):
	cells = grid
	side = width

func configure_scene():
	formula = 1
	limit = 2147483647
	maximum = side
	enabled = false

static func key(p:Vector2i) -> int:
	return (((p.x<<16)|p.y)<<32)>>32

static func from_key(code:int) -> Vector2i:
	return Vector2i((code>>16)&65535,code&65535)

func inside(p:Vector2i) -> bool:
	return p.x>=0 and p.y>=0 and p.x<side and p.y<side

func cost(p:Vector2i) -> int:
	return cells[p.x*side+p.y] if inside(p) else 0

# Equal scores retain heap order. A cheaper route adds a second entry.
func push(p:Vector2i):
	var i := frontier.size()
	frontier.append(p)
	while i>0:
		var parent := (i-1)>>1
		if score[frontier[parent]]<=score[p]:
			break
		frontier[i] = frontier[parent]
		i = parent
	frontier[i] = p

func pop() -> Vector2i:
	var head := frontier[0]
	var last:Vector2i = frontier.pop_back()
	if not frontier.is_empty():
		var i := 0
		while i*2+1<frontier.size():
			var child := i*2+1
			if child+1<frontier.size() and score[frontier[child+1]]<score[frontier[child]]:
				child += 1
			if score[last]<=score[frontier[child]]:
				break
			frontier[i] = frontier[child]
			i = child
		frontier[i] = last
	return head

func find(start:Vector2i,goal:Vector2i) -> Array[Vector2i]:
	frontier.clear()
	score.clear()
	if side<=0 or cells.size()!=side*side or not inside(start) or not inside(goal):
		return []
	stopped = false
	cancelled = false
	var processed := 0
	if debug_steps:
		report(1,Vector2i.ZERO,start)
		report(2,Vector2i.ZERO,goal)
	var previous := {start:start}
	var distance := {start:0}
	var closed := {}
	score[start] = estimate
	push(start)
	while not frontier.is_empty() and not cancelled:
		var current := pop()
		if closed.has(current):
			continue
		if debug_steps:
			report(16,Vector2i.ZERO,current)
		if current==goal:
			var result:Array[Vector2i] = [goal]
			while current!=start:
				current = previous[current]
				result.append(current)
			if debug_path:
				for point in result:
					report(32,previous[point],point,score[point],distance[point])
			stopped = true
			result.reverse()
			return simplify(result)
		if processed>limit:
			break
		for step:Vector2i in STEPS:
			if not diagonal and step.x and step.y:
				continue
			var cell := current+step
			var weight := cost(cell)
			if weight==0 or (not reopen and closed.has(cell)):
				continue
			if heavy and step.x and step.y:
				weight = int(weight*2.41)
			var next:int = distance[current]+weight
			if turns:
				var horizontal:bool = current.x!=previous[current].x
				if (step.x and not horizontal) or (step.y and horizontal):
					var remaining := (goal-cell).abs()
					next+=remaining.x+remaining.y
			if enabled and penalty.size()==cells.size():
				next+=maximum-mini(penalty[cell.x*side+cell.y],3)
			if distance.has(cell) and distance[cell]<=next:
				continue
			distance[cell] = next
			previous[cell] = current
			closed.erase(cell)
			var delta := (goal-cell).abs()
			var h := estimate*(delta.x+delta.y) if formula==1 else heuristic(cell,goal,delta)
			if tie:
				var a := current-goal
				var b := start-goal
				h+=int(absi(a.x*b.y-b.x*a.y)*0.001)
			score[cell] = next+h
			if debug_steps:
				report(4,current,cell,score[cell],next)
			push(cell)
		processed+=1
		closed[current] = true
		if debug_steps:
			report(8,Vector2i.ZERO,current,score[current],distance[current])
	stopped = true
	return []

# Exact cell-edge hits touch both cells. Mirror single-precision line arithmetic.
static func single(value:float) -> float:
	return Vector2(value,0).x

# Return the touched cells as a rectangle to avoid allocating a list
# for every sample of a long path. Exact corners cover four cells.
static func touched(hit:Vector2) -> Rect2i:
	var cell := Vector2i(hit)
	var edge := Vector2i(int(hit.x==cell.x),int(hit.y==cell.y))
	return Rect2i(cell-edge,edge+Vector2i.ONE)

func barrier(a:Vector2i,b:Vector2i) -> bool:
	if a==b:
		return false
	if cost(b)==0:
		return true
	var first := Vector2(a)+Vector2(0.5,0.5)
	var span := (b-a).abs()
	var along_x := span.x>span.y
	var axis := 0 if along_x else 1
	var slope := single(float(a.y-b.y)/(a.x-b.x)) if a.x!=b.x else 0.0
	var intercept := single(first.y-single(slope*first.x))
	var low := mini(a[axis],b[axis])
	for i in range(low,maxi(a[axis],b[axis])+1):
		var sample := i+0.5 if i==low else float(i)
		var hit := first
		if along_x:
			hit = Vector2(sample,single(slope*sample)+intercept)
		else:
			hit = Vector2(first.x if a.x==b.x else single(sample-intercept)/slope,sample)
		var covered := touched(hit)
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				if cost(Vector2i(x,y))==0:
					return true
	return false

func simplify(path:Array[Vector2i]) -> Array[Vector2i]:
	if path.size()<3:
		return path
	var heading := path[-1]-path[-2]
	for i in range(path.size()-3,-1,-1):
		var delta := path[i+1]-path[i]
		if delta==heading:
			path.remove_at(i+1)
		heading = delta
	var stop := path.size()-1
	while stop>=2:
		for start in range(stop-1):
			if not barrier(path[stop],path[start]):
				for i in range(stop-1,start,-1):
					path.remove_at(i)
				stop = start
				break
		stop -= 1
	return path

# The second pass uses the rasterized center line, not every touching cell.
func crosses(start:Vector2i,goal:Vector2i) -> bool:
	var p := start
	var delta := (goal-start).abs()
	var step := (goal-start).sign()
	var error := delta.x-delta.y
	while p!=goal:
		var twice := 2*error
		if twice > -delta.y:
			error -= delta.y
			p.x += step.x
		if twice < delta.x:
			error += delta.x
			p.y += step.y
		if cost(p)==0:
			return true
	return false

func smooth(path:Array[Vector2i]) -> Array[Vector2i]:
	if path.size()<2:
		return path
	var result:Array[Vector2i] = [path[0]]
	for i in range(2,path.size()):
		if crosses(result[-1],path[i]):
			result.append(path[i-1])
	result.append(path[-1])
	return result
