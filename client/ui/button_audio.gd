extends Node

var pending := 0
var target:BaseButton

func _input(event):
	clear_target()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and not event.canceled:
		observe(get_viewport().gui_get_hovered_control())
	elif event is InputEventScreenTouch and not event.pressed and not event.canceled:
		observe(get_viewport().gui_get_focus_owner())
	elif event.is_action_released("ui_accept"):
		observe(get_viewport().gui_get_focus_owner())

func observe(control:Control):
	if control is BaseButton and not control.disabled:
		target = control
		target.pressed.connect(activated)

func activated():
	clear_target()
	pending += 1

func clear_target():
	if is_instance_valid(target) and target.pressed.is_connected(activated):
		target.pressed.disconnect(activated)
	target = null

func take() -> int:
	clear_target()
	var count := pending
	pending = 0
	return count
