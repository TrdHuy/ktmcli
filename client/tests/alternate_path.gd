extends RefCounted

# Isolated reference compatibility for the unused fixed endpoint search.
# Gameplay uses game/world/route.gd.
const START := Vector2i(88,159)
const END := Vector2i(81,160)
var size := Vector2i.ZERO
var capacity := Vector2i.ZERO
var last_path
var walls := {}
var scores := {}
var distances := {}
var closed := {}
var parents := {}
var frontier := []
var indexes := {}

func resize(dimensions:Vector2i):
	# The scratch grid only grows, but every resize replaces the
	# obstruction map, including a resize to the previous dimensions.
	capacity = capacity.max(dimensions)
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
	if not indexes.has(point):
		indexes[point] = frontier.size()
		frontier.append(point)
	var index:int = indexes[point]
	while index>0:
		var parent := (index-1)>>1
		if scores[frontier[parent]]<=scores[point]:
			break
		swap(index,parent)
		index = parent

func pop() -> Vector2i:
	var result:Vector2i = frontier[0]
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

func search(target:Vector2i=END):
	clear_nodes()
	clear_heap()
	# Only the heuristic uses the requested endpoint. The reference
	# overrides the destination inside its loop before the first step.
	var node := START
	var cost := single(sqrt(2))
	distances[node] = 0.0
	scores[node] = single(cost*absi(node.x-target.x))
	while node!=END:
		for x in range(node.x-1,node.x+2):
			for y in range(node.y-1,node.y+2):
				var next := Vector2i(x,y)
				if next==node or not walkable(next) or not diagonal(node,next):
					continue
				var distance := single(distances[node]+(1.0 if x==node.x or y==node.y else cost))
				# Both axes of the pinned heuristic use the horizontal delta.
				var score := single(distance+single(cost*absi(x-target.x)))
				if score>=scores.get(next,INF):
					continue
				scores[next] = score
				distances[next] = distance
				parents[next] = node
				if not closed.has(next):
					enqueue(next)
		closed[node] = true
		if frontier.is_empty():
			return null
		node = pop()
	var points := [[node.x,node.y]]
	while node!=START:
		node = parents[node]
		points.push_front([node.x,node.y])
	last_path = points
	return points
