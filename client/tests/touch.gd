extends RefCounted

static func contact(slot:int,where:Vector2,down:bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = slot
	event.position = where
	event.pressed = down
	return event

static func drag(slot:int,where:Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = slot
	event.position = where
	return event
