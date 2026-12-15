extends RefCounted

const WINDOW := Vector2i(10,6)
const FOLLOW_SECONDS := 0.5
var part := Vector2i(2048,2048)
var grid := Rect2i(0,0,8,4)
var window := Rect2i()
var previous := 0
var remaining := 0.0

func configure(definition:Dictionary):
	grid = Rect2i(0,0,int(definition.HorizontalCount),int(definition.VerticalCount))
	part = Vector2i(definition.get("PartWidth",2048),definition.get("PartHeight",2048))
	reset()

func reset():
	previous = 0
	remaining = 0.0
	window = Rect2i()

func layer(cell:Vector2i) -> int:
	return cell.y*grid.size.x+cell.x+1 if grid.has_point(cell) else -1

func follow(hero:Vector2,dt:float):
	remaining -= dt
	if remaining>0.0 and not is_zero_approx(remaining):
		return
	remaining = FOLLOW_SECONDS
	var id := layer(Vector2i(hero)/part)
	if previous==id:
		return
	previous = id
	# Both divisions truncate toward zero, including negative map-edge offsets.
	var offset := part*(WINDOW-Vector2i.ONE)/2
	var first := Vector2i(hero-Vector2(offset))/part
	window = grid.intersection(Rect2i(first,WINDOW))

func plan(positions:Dictionary,origin:Vector2,area:Rect2,hero:Vector2,dt:float) -> Array:
	positions.clear()
	if part.x<=0 or part.y<=0:
		return []
	var cells := grid
	if hero.is_finite():
		follow(hero,dt)
		cells = window
	# Keep only visible rectangles for decoding. Unseen layers need no GPU texture.
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			var rect := Rect2(origin+Vector2(Vector2i(x,-y-1)*part),Vector2(part))
			if area.intersects(rect):
				positions[layer(Vector2i(x,y))] = rect
	return positions.keys()
