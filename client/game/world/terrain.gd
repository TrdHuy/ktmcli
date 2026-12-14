extends Node2D
const Coordinates = preload("res://game/world/coordinates.gd")
var mask := PackedByteArray()
var zones := PackedByteArray()
var side := 1024
var extent := Vector2i(744,334)
var search_area := Vector2i(745,745)
var layout := Vector2i(8,4)
var positions := {}
var tiles := {}

func route(start:Vector2i,goal:Vector2i) -> Array[Vector2i]:
	var search := preload("res://game/world/route.gd").new(mask,side)
	return search.smooth(search.find(start,goal))

func walkable(p:Vector2) -> bool:
	if not (p.x>=20 and p.y>=20 and p.x<extent.x*20 and p.y<extent.y*20):
		return false
	# The movement path casts to a world point before dividing by grid size.
	var world:Vector2i = Coordinates.truncate(p)
	var cell:Vector2i = Coordinates.truncate(Vector2(world)/20.0)
	return mask[cell.x*side+cell.y]!=0

func plan(origin:Vector2,area:Rect2) -> Array:
	positions.clear()
	for y in layout.y:
		for x in layout.x:
			var target := Rect2(origin+Vector2(x,-y-1)*2048,Vector2.ONE*2048)
			if area.intersects(target):
				var id := y*layout.x+x+1
				positions[id] = target
	return positions.keys()

func render(sheets:Dictionary):
	tiles = sheets
	queue_redraw()

func _draw():
	for id in tiles:
		if positions.has(id):
			draw_texture_rect(tiles[id],positions[id],false)

# Padded matrix, search area and original walkable extent are distinct.
func can_move(cell:Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<extent.x and cell.y<extent.y and mask[cell.x*side+cell.y]!=0

func nearby(cell:Vector2i) -> Vector2i:
	if cell.x>=side-1 or cell.y>=side-1 or mask[cell.x*side+cell.y]==1:
		return cell
	const ORDER := [Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1),
		Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
	for radius in range(1,maxi(search_area.x,search_area.y)+1):
		for direction:Vector2i in ORDER:
			var other := cell+direction*radius
			if other.x>=0 and other.y>=0 and other.x<search_area.x and other.y<search_area.y and mask[other.x*side+other.y]==1:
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
		if p.x>=side-1 or p.y>=side-1:
			continue
		if mask[p.x*side+p.y]==0:
			break
		count += 1
		last = p
	return last if count>1 else null

func journey(origin:Vector2,target:Vector2,actor:Vector2) -> Dictionary:
	var result := {"origin":origin,"target":target,"path":null}
	if mask.size()!=side*side or zones.size()!=mask.size():
		return result
	for p in [origin,target,actor]:
		if not p.is_finite() or p.x<0 or p.y<0 or p.x>=side*20 or p.y>=side*20:
			return result
	var a := Vector2i(origin/20.0)
	var b := Vector2i(target/20.0)
	if (zones[a.x*side+a.y]>>1)!=(zones[b.x*side+b.y]>>1):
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

func configure(data:Dictionary,definition:Dictionary):
	side = data.side
	extent = Vector2i(data.bounds[2],data.bounds[3])
	search_area = Vector2i(ceili(data.bounds[0]/20.0),ceili(data.bounds[1]/20.0))
	layout = Vector2i(definition.HorizontalCount,definition.VerticalCount)
	mask = data.mask
	zones = data.zones
	positions.clear()
	tiles.clear()

func joystick_route(origin:Vector2,target:Vector2) -> Dictionary:
	var a := Vector2i(origin/20.0)
	var b := Vector2i(target/20.0)
	var grid := Rect2i(0,0,side,side)
	if not grid.has_point(a) or zones.size()!=side*side or mask.size()!=zones.size():
		return {"path":null}
	if not grid.has_point(b) or (zones[a.x*side+a.y]>>1)!=(zones[b.x*side+b.y]>>1):
		var limit = last_free(a,b.clamp(Vector2i.ZERO,Vector2i.ONE*(side-1)))
		if limit==null:
			return {"path":null}
		target = Vector2(limit*20)
	return journey(origin,target,origin)
