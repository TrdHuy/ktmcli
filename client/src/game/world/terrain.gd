extends Node2D
const Coordinates = preload("coordinates.gd")
var mask := PackedByteArray()
var zones := PackedByteArray()
var side := 1024
var extent := Vector2i(744,334)
var layers = preload("map_layers.gd").new()
var positions := {}
var tiles := {}

var navigation := KtmNavigation.new()
var route_reported := false

# Whole-pixel points from origin to target. Every leg stays on free cells.
func route(origin:Vector2,target:Vector2) -> Array[Vector2]:
	var path:Array[Vector2] = []
	path.assign(navigation.route(mask,side,Vector2i(origin),Vector2i(target)))
	if not route_reported and path.size()>1:
		print("KTM_ROUTE native cells")
		route_reported = true
	return path

# The walk mask as data for ktmcore: [mask, side, extent].
func cells() -> Array:
	return [mask,side,extent]

func walkable(p:Vector2) -> bool:
	return navigation.walkable(cells(),p)

func plan(origin:Vector2,area:Rect2,hero:=Vector2.INF,dt:=0.0) -> Array:
	return layers.plan(positions,origin,area,hero,dt)

# The camera padding buys decode time before an image is actually needed.
# Keep every tile touched by either view synchronous, including edge pixels.
func margin_tiles(viewport:Rect2,radar:Rect2) -> Array:
	var result := []
	for id in positions:
		var box:Rect2 = positions[id]
		if not box.intersects(viewport,true) and not box.intersects(radar,true):
			result.append(id)
	return result

func render(sheets:Dictionary):
	tiles = sheets
	queue_redraw()

func _draw():
	for id in tiles:
		if positions.has(id):
			var box:Rect2 = positions[id]
			var share:Vector2 = layers.share(id)
			if share==Vector2.ONE:
				draw_texture_rect(tiles[id],box,false)
			elif share.x>0.0 and share.y>0.0:
				# Phần đệm nằm ở bên phải và phía trên của ô.
				var sheet:Vector2 = tiles[id].get_size()
				var skip := Vector2(0,1.0-share.y)
				draw_texture_rect_region(tiles[id],Rect2(box.position+box.size*skip,box.size*share),Rect2(sheet*skip,sheet*share))

# Padded matrix, search area and original walkable extent are distinct.
func can_move(cell:Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<mini(extent.x,side-1) and cell.y<mini(extent.y,side-1) \
		and mask.size()==side*side and mask[cell.x*side+cell.y]!=0

# The closest spot on a free cell for someone inside a wall. The server takes a
# move that starts at most 200 px from where it last had the player.
func foothold(point:Vector2) -> Vector2:
	const REACH := 8
	point = Vector2(Vector2i(point))
	var cell := Vector2i(point/20.0)
	var best := point
	var nearest := REACH*20.0
	for x in range(cell.x-REACH,cell.x+REACH+1):
		for y in range(cell.y-REACH,cell.y+REACH+1):
			if can_move(Vector2i(x,y)):
				var corner := Vector2(x,y)*20
				var spot := point.clamp(corner,corner+Vector2.ONE*19)
				var gap := point.distance_to(spot)
				if gap<nearest:
					nearest = gap
					best = spot
	return best

# The low bit belongs to opacity, all other bits identify connected regions.
func has_path(origin:Vector2,target:Vector2) -> bool:
	if zones.size()!=side*side or not origin.is_finite() or not target.is_finite():
		return false
	var bounds := Rect2(Vector2.ZERO,Vector2.ONE*side*20)
	if not bounds.has_point(origin) or not bounds.has_point(target):
		return false
	var a := Vector2i(origin/20)
	var b := Vector2i(target/20)
	return (zones[a.x*side+a.y]>>1)==(zones[b.x*side+b.y]>>1)

func linear_point(origin:Vector2,target:Vector2) -> Vector2:
	if not origin.is_finite() or not target.is_finite():
		return origin
	var a := Vector2i(origin/20)
	var b := Vector2i(target/20)
	if a==b:
		return origin
	var last = last_free(a,b)
	return origin if last==null else Vector2(last*20)

func last_free(start:Vector2i,goal:Vector2i):
	var points:Array[Vector2i] = []
	bresenham(points,start,goal)
	return points.back() if points.size()>1 else null

func bresenham(points:Array[Vector2i],start:Vector2i,goal:Vector2i) -> bool:
	points.clear()
	var bounds := Rect2i(0,0,side,side)
	if mask.size()!=side*side or not bounds.has_point(start) or not bounds.has_point(goal):
		return false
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
	for x in range(a.x,b.x+1):
		points.append(Vector2i(y,x) if steep else Vector2i(x,y))
		error -= rise
		if error<0:
			y += 1 if a.y<b.y else -1
			error += span
	if reverse:
		points.reverse()
	var count := 0
	var length := points.size()
	for p in points:
		if p.x>=side-1 or p.y>=side-1:
			continue
		if mask[p.x*side+p.y]==0:
			break
		points[count] = p
		count += 1
	points.resize(count)
	return count==length

func journey(origin:Vector2,target:Vector2,actor:Vector2) -> Dictionary:
	var result := {"origin":origin,"target":target,"path":null}
	if mask.size()!=side*side or zones.size()!=mask.size():
		return result
	for p in [origin,target,actor]:
		if not p.is_finite() or p.x<0 or p.y<0 or p.x>=side*20 or p.y>=side*20:
			return result
	# Someone inside a wall steps out first, then follows the route.
	var way_out := []
	if not can_move(Vector2i(origin/20.0)):
		origin = foothold(origin)
		if not can_move(Vector2i(origin/20.0)):
			return result
		result.origin = origin
		way_out = [origin]
	var a := Vector2i(origin/20.0)
	var b := Vector2i(target/20.0)
	if not has_path(origin,target):
		return result
	if not can_move(b):
		var limit = last_free(Vector2i(actor/20.0),b)
		if limit==null:
			return result
		b = limit
		result.target = Vector2(b*20)
	if a==b:
		result.path = way_out+[result.origin,result.target]
		return result
	if not can_move(b):
		return result
	var nodes := route(result.origin,result.target)
	result.path = way_out+nodes if nodes else []
	return result

func configure(data:Dictionary,definition:Dictionary):
	side = data.side
	extent = Vector2i(data.bounds[2],data.bounds[3])
	layers.configure(definition)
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
	var trapped := not can_move(a)
	if trapped:
		origin = foothold(origin)
		if not can_move(Vector2i(origin/20.0)):
			return {"path":null}
	if not has_path(origin,target):
		target = linear_point(origin,Vector2(b.clamp(Vector2i.ZERO,Vector2i.ONE*(side-1))*20))
		if target==origin and not trapped:
			return {"path":null}
	var result := journey(origin,target,origin)
	return journey(origin,origin,origin) if trapped and not result.path else result
