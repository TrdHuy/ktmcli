extends RefCounted

# Isolated reference compatibility for the unused fixed endpoint search.
# Gameplay uses game/world/route.gd.
const START := Vector2i(88,159)
const END := Vector2i(81,160)
var size := Vector2i.ZERO
static var capacity := Vector2i.ZERO
var last_path
var origin := START
var destination := END
var walls := {}
static var scores := {}
static var distances := {}
static var closed := {}
static var parents := {}
var frontier := []
var indexes := {}

func resize(dimensions:Vector2i):
	# The scratch grid only grows, but every resize replaces the
	# obstruction map, including a resize to the previous dimensions.
	if dimensions.x>capacity.x or dimensions.y>capacity.y:
		capacity = capacity.max(dimensions)
		clear_nodes()
	size = dimensions
	walls.clear()

func walkable(point:Vector2i) -> bool:
	return point.x>=0 and point.y>=0 and point.x<size.x and point.y<size.y and not walls.has(point)

func set_cell(point:Vector2i,allowed:bool):
	if allowed:
		walls.erase(point)
	else:
		walls[point] = true

func diagonal(a:Vector2i,b:Vector2i) -> bool:
	return walkable(Vector2i(a.x,b.y)) and walkable(Vector2i(b.x,a.y))

func swap(a:int,b:int):
	var temp = frontier[a]
	frontier[a] = frontier[b]
	frontier[b] = temp
	indexes[frontier[a]] = a
	indexes[frontier[b]] = b

func enqueue(point:Vector2i):
	indexes[point] = frontier.size()
	frontier.append(point)
	update(indexes[point],point)

func update(index:int,point:Vector2i):
	while index>0:
		var parent := (index-1)>>1
		if scores[frontier[parent]]<=scores[point]:
			break
		swap(index,parent)
		index = parent

func pop() -> Vector2i:
	var result:Vector2i = frontier[0]
	# When two entries shrink to one, the reference removes the root
	# without reindexing the survivor. Its next parent comparison is itself.
	if frontier.size()<=2:
		frontier.pop_front()
		indexes.erase(result)
		return result
	swap(0,frontier.size()-1)
	frontier.pop_back()
	indexes.erase(result)
	var index := 0
	while index*2+1<frontier.size():
		var child := index*2+1
		if child+1<frontier.size() and scores[frontier[child+1]]<=scores[frontier[child]]:
			child+=1
		if scores[frontier[index]]<=scores[frontier[child]]:
			break
		swap(index,child)
		index = child
	return result

static func single(value:float) -> float:
	return Vector2(value,0).x

func describe() -> String:
	var weights := PackedStringArray()
	for cell in frontier:
		var value:float = scores[cell]
		weights.append(str(int(value)) if value==int(value) else String.num(value))
	return ",".join(weights)

func clear_heap():
	frontier.clear()
	indexes.clear()

func clear_nodes():
	scores.clear()
	distances.clear()
	closed.clear()
	parents.clear()

func search(target:Vector2i=END,start:Vector2i=START):
	clear_nodes()
	clear_heap()
	origin = start
	destination = target
	distances[start] = 0.0
	scores[start] = single(single(sqrt(2))*absi(start.x-target.x))
	return resume()

func resume():
	# Only the heuristic uses the requested endpoint. The reference
	# overrides the destination inside its loop before the first step.
	var node := START
	var cost := single(sqrt(2))
	while node!=END:
		for x in range(node.x-1,node.x+2):
			for y in range(node.y-1,node.y+2):
				var next := Vector2i(x,y)
				if next==node or not walkable(next) or not diagonal(node,next):
					continue
				var distance := single(distances.get(node,0.0)+(1.0 if x==node.x or y==node.y else cost))
				# Both axes of the pinned heuristic use the horizontal delta.
				var score := single(distance+single(cost*absi(x-destination.x)))
				if (closed.has(next) or indexes.has(next)) and score>=scores.get(next,0.0):
					continue
				scores[next] = score
				distances[next] = distance
				parents[next] = node
				if indexes.has(next):
					update(indexes[next],next)
				elif not closed.has(next):
					enqueue(next)
		closed[node] = true
		if frontier.is_empty():
			return null
		node = pop()
	destination = node
	var points := [[node.x,node.y]]
	while node!=origin:
		# A missing parent is (0,0) on a freshly cleared grid. Stop if
		# the requested start is not on the chain instead of looping.
		if points.size()>parents.size()+1:
			return null
		node = parents.get(node,Vector2i.ZERO)
		points.push_front([node.x,node.y])
	last_path = points
	return points
