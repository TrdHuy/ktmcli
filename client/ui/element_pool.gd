extends RefCounted

# A pool belongs to one control type. The canvas owns its children, so
# releasing a control does not remove it from the scene tree.
var capacity:int
var idle:Array[Control] = []
var busy := {}
var serial := 0

func _init(limit:int):
	capacity = limit

func size() -> int:
	return idle.size()

func can_grow() -> bool:
	return capacity<0 or idle.size()+busy.size()<capacity

func register(control:Control) -> bool:
	if not is_instance_valid(control) or control.is_queued_for_deletion() or not can_grow() or busy.has(control) or idle.has(control):
		return false
	control.hide()
	control.position = Vector2.ZERO
	idle.append(control)
	return true

func take() -> Control:
	while idle:
		var control:Control = idle.pop_front()
		if not is_instance_valid(control) or control.is_queued_for_deletion():
			continue
		serial += 1
		busy[control] = serial
		control.show()
		return control
	return null

func release(control:Control,token:int) -> bool:
	# A delayed expiry must not hide a newer message in the same label.
	if not busy.has(control) or busy[control]!=token:
		return false
	busy.erase(control)
	if is_instance_valid(control) and not control.is_queued_for_deletion():
		control.hide()
		control.position = Vector2.ZERO
		idle.append(control)
	return true
