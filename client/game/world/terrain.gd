extends Node2D
const Coordinates = preload("res://game/world/coordinates.gd")
var mask := PackedByteArray()
var zones := PackedByteArray()
var positions := {}
var tiles := {}

func route(start:Vector2i,goal:Vector2i) -> Array[Vector2i]:
	var search := preload("res://game/world/route.gd").new(mask,1024)
	return search.smooth(search.find(start,goal))

func walkable(p:Vector2) -> bool:
	if not (p.x>=20 and p.y>=20 and p.x<14880 and p.y<6680):
		return false
	# The movement path casts to a world point before dividing by grid size.
	var world:Vector2i = Coordinates.truncate(p)
	var cell:Vector2i = Coordinates.truncate(Vector2(world)/20.0)
	return mask[cell.x*1024+cell.y]!=0

func plan(origin:Vector2,area:Rect2) -> Array:
	positions.clear()
	for y in 4:
		for x in 8:
			var target := Rect2(origin+Vector2(x,-y-1)*2048,Vector2.ONE*2048)
			if area.intersects(target):
				var id := y*8+x+1
				positions[id] = target
	return positions.keys()

func render(sheets:Dictionary):
	tiles = sheets
	queue_redraw()

func _draw():
	for id in tiles:
		if positions.has(id):
			draw_texture_rect(tiles[id],positions[id],false)

# The map has a padded 1024-square matrix, a 745-square search area and
# a smaller original walkable extent. Grid and world coordinates are distinct.
func can_move(cell:Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<744 and cell.y<334 and mask[cell.x*1024+cell.y]!=0

func nearby(cell:Vector2i) -> Vector2i:
	if cell.x>=1023 or cell.y>=1023 or mask[cell.x*1024+cell.y]==1:
		return cell
	const ORDER := [Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1),
		Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
	for radius in range(1,746):
		for direction:Vector2i in ORDER:
			var other := cell+direction*radius
			if other.x>=0 and other.y>=0 and other.x<745 and other.y<745 and mask[other.x*1024+other.y]==1:
				return other
	return cell

func last_free(start:Vector2i,goal:Vector2i):
	var steep := absi(goal.y-start.y)>absi(goal.x-start.x)
	var a := Vector2i(start.y,start.x) if steep else start
	var b := Vector2i(goal.y,goal.x) if steep else goal
	var reverse := a.x>b.x
	if reverse:
		var swap := a
		a = b
		b = swap
	var span := b.x-a.x
	var rise := absi(b.y-a.y)
	var error := span>>1
	var y := a.y
	var points:Array[Vector2i] = []
	for x in range(a.x,b.x+1):
		points.append(Vector2i(y,x) if steep else Vector2i(x,y))
		error -= rise
		if error<0:
			y += 1 if a.y<b.y else -1
			error += span
	if reverse:
		points.reverse()
	var count := 0
	var last:Vector2i
	for p in points:
		if p.x>=1023 or p.y>=1023:
			continue
		if mask[p.x*1024+p.y]==0:
			break
		count += 1
		last = p
	return last if count>1 else null

func journey(origin:Vector2,target:Vector2,actor:Vector2) -> Dictionary:
	var result := {"origin":origin,"target":target,"path":null}
	if mask.size()!=1048576 or zones.size()!=mask.size():
		return result
	for p in [origin,target,actor]:
		if not p.is_finite() or p.x<0 or p.y<0 or p.x>=20480 or p.y>=20480:
			return result
	var a := Vector2i(origin/20.0)
	var b := Vector2i(target/20.0)
	if (zones[a.x*1024+a.y]>>1)!=(zones[b.x*1024+b.y]>>1):
		return result
	if not can_move(a):
		a = nearby(a)
		result.origin = Vector2(a*20)
		if not can_move(a):
			return result
	if not can_move(b):
		var limit = last_free(Vector2i(actor/20.0),b)
		if limit==null:
			return result
		b = limit
		result.target = Vector2(b*20)
	if a==b:
		result.path = [result.origin,result.target]
		return result
	if not can_move(b):
		return result
	var nodes := route(a,b)
	result.path = []
	if nodes.size()>=2:
		result.path.append(result.origin)
		for i in range(1,nodes.size()-1):
			result.path.append(Vector2(nodes[i]*20))
		result.path.append(result.target)
	return result
