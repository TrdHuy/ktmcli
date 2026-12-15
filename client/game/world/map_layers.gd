extends RefCounted

const WINDOW := Vector2i(10,6)
const FOLLOW_SECONDS := 0.5
var part := Vector2i(2048,2048)
var grid := Rect2i(0,0,8,4)
var window := Rect2i()
var slots := []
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
	slots = []

func layer(cell:Vector2i) -> int:
	return cell.y*grid.size.x+cell.x+1 if grid.has_point(cell) else -1

func follow(hero:Vector2,dt:float):
	remaining -= dt
	# A large position correction can cross the entire active window
	# between regular samples. Resolve the new cell before the next draw.
	if remaining>0.0 and not is_zero_approx(remaining) and window.has_point(Vector2i(hero)/part):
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
	# Slot order is column-major, but a valid layer ID is row-major.
	# Outside slots still complete the loading barrier.
	slots = []
	for x in WINDOW.x:
		for y in WINDOW.y:
			slots.append(layer(first+Vector2i(x,y)))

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

# Use an isolated window while loading. The previous map may still be drawn.
static func entrance(definition:Dictionary,spawn:Vector2,view:Vector2,distance:float) -> Dictionary:
	if not definition.has_all(["HorizontalCount","VerticalCount"]) or not spawn.is_finite():
		return {}
	var initial = new()
	initial.configure(definition)
	var focus := (view/2+Vector2(0,44)).round()
	var origin := focus-spawn.round()*Vector2(1,-1)
	var zoom := 300.0/clampf(distance,150.0,450.0)
	var area := Rect2(focus-focus/zoom,view/zoom).grow(120)
	if definition.get("ShowMiniMap",false):
		area = area.merge(Rect2(focus-Vector2(600,600),Vector2(1200,1200)))
	var visible:Array = initial.plan({},origin,area,spawn,0.0)
	return {"slots":initial.slots,"visible":visible}
