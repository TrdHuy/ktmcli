extends Node2D
var mask := PackedByteArray()
var positions := {}
var tiles := {}

func walkable(p:Vector2) -> bool:
	return p.x>=20 and p.y>=20 and p.x<14880 and p.y<6680 and mask[floori(p.x/20)*1024+floori(p.y/20)]!=0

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
