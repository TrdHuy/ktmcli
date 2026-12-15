extends RefCounted

const Click = preload("res://game/input/world_click.gd")
# Model (-160,-120), collider center (160,170), size 100 x 150.
const BOX := Rect2(-50,-125,100,150)

var touches := {}
var generation := -1
var residents := {}
var points := {}
var pending := {}
var destination:Variant = null

func cancel():
	pending = {}
	destination = null

func clear():
	cancel()
	touches.clear()
	residents = {}
	points = {}

func hit(game,position:Vector2) -> Dictionary:
	if not game.online or game.frozen or not game.state.has("area"):
		return {}
	if generation!=game.sprites.crowd.generation or not game.sprites.crowd.live:
		return {}
	var mouse:Vector2 = game.to_local(position)
	var front := -INF
	var result := {}
	# Use separate records, as an effect zone and a gathering point share
	# the same render-row layout and may even have the same numeric ID.
	for gather in [false,true]:
		var records:Dictionary = points if gather else residents
		for id in records:
			var row:Dictionary = records[id]
			var prefs:Array = game.display if gather or game.display_queue.order.is_empty() else game.display_queue.settings(game.display_queue.NPC,id,row,game.display)
			if prefs[7]:
				continue
			var point := Vector2(row[4],row[5]) if gather else Vector2(row[5],row[6])
			var pos:Vector2 = game.state.origin+point*Vector2(1,-1)
			if pos.y<front or not game.state.area.has_point(pos) or not BOX.has_point(mouse-pos):
				continue
			front = pos.y
			result = {"id":id,"row":row,"point":point,"gather":gather}
	return result

func press(game,event:InputEventScreenTouch) -> bool:
	var target := hit(game,event.position)
	return Click.press(touches,event,target.get("id",-1),target.get("row"))

func release(game,event:InputEventScreenTouch) -> bool:
	if not touches.has(event.index):
		return false
	var target := hit(game,event.position)
	if not Click.release(touches,event,target.get("id",-1),target.get("row")):
		return false
	pending = target
	destination = null
	return true

func step(game,session:Dictionary,now:int) -> Dictionary:
	if generation!=game.sprites.crowd.generation:
		clear()
		generation = game.sprites.crowd.generation
	if session.phase!="playing" or not game.online or game.frozen:
		if touches or pending or residents or points:
			clear()
		return {}
	residents = session.residents
	points = session.gather_points
	if not pending:
		return {}
	var target := pending
	var records:Dictionary = points if target.gather else residents
	if not is_same(records.get(target.id),target.row) or not game.alive or game.striking or game.casting.waiting:
		cancel()
		return {}
	if destination!=null:
		if not game.pad.intent.is_zero_approx() or (game.motion.path and game.motion.path.back()!=destination):
			cancel()
			return {}
		if game.motion.path:
			return {}
		if game.hero.distance_to(destination)>1.0:
			cancel()
			return {}
	cancel()
	if session.has_stall:
		return {"warning":"Trong trạng thái bán hàng không thể thao tác!"}
	if not game.conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể thao tác!"}
	game.interrupt_activity()
	var point:Vector2 = target.point
	if game.hero.distance_to(point)<=50.0:
		if not game.conditions.action_allowed():
			return {}
		if target.gather:
			return {"collect":target.id}
		game.sprites.crowd.watch(target.id,game.hero,now)
		return {"npc":target.id}
	var goal := Vector2(Vector2i(point.move_toward(game.hero,45.0)))
	if not game.terrain.walkable(goal):
		goal = point
	if not game.terrain.walkable(goal):
		return {"warning":"Vị trí này không đến được!"} if target.gather else {}
	var route:Dictionary = game.walk_to(goal)
	if route.has("path") and game.motion.path:
		pending = target
		destination = game.motion.path.back()
	return route
