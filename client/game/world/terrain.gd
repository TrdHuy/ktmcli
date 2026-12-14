extends Node2D
const Coordinates = preload("res://game/world/coordinates.gd")
var mask := PackedByteArray()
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
