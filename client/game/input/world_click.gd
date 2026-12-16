extends RefCounted

# OtherRole's Model is offset (-160,-120) and the box center is (150,170).
# Flip the vertical axis when projecting the collider into the drawn scene.
const ROLE_BOX := Rect2(-60,-125,100,150)
# Monsters, NPCs and gathering points share a Model collider centered at
# (160,170). Hiding its Body child leaves the collider enabled.
const CREATURE_BOX := Rect2(-50,-125,100,150)

static func role_at(point:Vector2,entries:Array,players:Dictionary,local_id:int) -> int:
	var result := -1
	var front := -INF
	for entry in entries:
		var id:int = entry.id
		# Visibility only toggles the model layers. The parent collider remains active.
		if id==local_id or entry.pos.y<front or not players.has(id) or players[id].hp<=0:
			continue
		if ROLE_BOX.has_point(point-entry.pos):
			result = id
			front = entry.pos.y
	return result

# A new press replaces the previous capture even if the operating system
# reuses the same finger index. The object check also guards recycled IDs.
static func press(touches:Dictionary,event:InputEventScreenTouch,id:int,identity=null) -> bool:
	touches.erase(event.index)
	if not event.pressed or event.canceled or id<0:
		return false
	touches[event.index] = {"id":id,"identity":identity}
	return true

static func release(touches:Dictionary,event:InputEventScreenTouch,id:int,identity=null) -> bool:
	var capture:Dictionary = touches.get(event.index,{})
	touches.erase(event.index)
	return not capture.is_empty() and not event.pressed and not event.canceled and capture.id==id and is_same(capture.identity,identity)
