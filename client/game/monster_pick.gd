extends RefCounted

var units := {}
var generation := -1
var attacking := -1
var elapsed := 0.0
var touches := {}

func stop():
	attacking = -1
	elapsed = 0.0

func tick(game,monsters:Dictionary,delta:float):
	units = monsters
	var current:int = game.sprites.crowd.generation
	if generation!=current:
		stop()
		touches.clear()
		generation = current
	if attacking<0:
		return
	if not game.online or game.frozen or not game.alive or attacking!=game.casting.selected or game.relations.target or not units.has(attacking) or units[attacking][9]<=0:
		stop()
		return
	elapsed += delta
	if elapsed>=0.5:
		elapsed = 0.0
		if game.casting.pending<0 and game.casting.chasing<0:
			game.queue_cast(0)

func hit(game,point:Vector2) -> int:
	var front := -INF
	var found := -1
	for entry in game.sprites.onscreen:
		if not entry.hostile or entry.pos.y<front:
			continue
		var id:int = entry.actor[0]
		if not units.has(id) or units[id][17]==10 or units[id][9]<=0:
			continue
		var frame:Dictionary = game.sprites.crowd.frame(entry,game.state.get("elapsed",0.0))
		if not frame:
			continue
		var r:Array = frame.rect
		var bounds := Rect2(entry.pos+Vector2(r[4],r[5]),Vector2(r[2],r[3]))
		if bounds.has_point(point):
			found = id
			front = entry.pos.y
	return found

func under(game,position:Vector2) -> int:
	if not game.online or not game.alive or game.frozen or game.display[7] or game.sprites.crowd.generation!=generation:
		return -1
	# The floating movement pad and action buttons are drawn directly on the canvas.
	var bounds:Vector2 = game.get_viewport_rect().size
	var area:Vector2 = game.pad.AREA*game.pad.canvas_scale(bounds)
	if Rect2(Vector2(game.pad_margin,bounds.y-area.y),area).has_point(position):
		return -1
	if position.distance_to(bounds-Vector2(160+game.pad_margin,147))<=76:
		return -1
	if position.distance_to(Vector2(bounds.x/2,48))<65:
		return -1
	if position.distance_to(Vector2(bounds.x-118-game.pad_margin,75))<=55:
		return -1
	return hit(game,game.to_local(position))

func press(game,event:InputEventScreenTouch) -> bool:
	touches.erase(event.index)
	if event.canceled:
		return false
	var id := under(game,event.position)
	if id<0:
		if event.position.distance_to(game.get_viewport_rect().size-Vector2(160+game.pad_margin,147))<=76:
			stop()
		return false
	touches[event.index] = id
	return true

func release(game,event:InputEventScreenTouch) -> bool:
	var id:int = touches.get(event.index,-1)
	touches.erase(event.index)
	if event.canceled or id<0 or id!=under(game,event.position):
		return false
	choose(game,id)
	return true

func choose(game,id:int):
	game.trip.stop()
	game.merchant.stop()
	game.hunt.clear()
	game.seeking = 0
	game.reached = 0
	game.objective = {}
	game.casting.chasing = -1
	game.relations.target = 0
	game.casting.selected = id
	attacking = id
	elapsed = 0.0
