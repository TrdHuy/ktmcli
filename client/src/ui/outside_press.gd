extends RefCounted

var opened := -1
var delay := -1.0

func arm():
	opened = Engine.get_process_frames()
	delay = -1.0

func inspect(event:InputEvent,bounds:Rect2):
	if opened==Engine.get_process_frames() or delay>=0:
		return
	# Decide on the press only. A held finger inside must not dismiss the
	# action menu before its button receives the release.
	var mouse:bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	if (mouse or event is InputEventScreenTouch) and event.pressed and not bounds.has_point(event.position):
		delay = 0.1

func expired(delta:float) -> bool:
	if delay<0:
		return false
	delay -= delta
	if delay>0:
		return false
	delay = -1.0
	return true
