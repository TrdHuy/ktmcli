extends Node

# Unity's ScrollRect receives a drag which starts on one of its buttons. A Godot
# Control stops the touch by default, so the list below never hears about it.
# Open the way on the press, before the engine routes it. Rows built later and
# panels added later need no setup of their own.
const DEADZONE := 8
var screen:Control

func _input(event):
	var mouse:bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	if (mouse or event is InputEventScreenTouch) and event.pressed:
		prepare(screen,event.position,false)

# These follow the finger themselves. An inner list keeps its own drag, as in Unity.
static func owns_drag(node:Control) -> bool:
	return node is ScrollContainer or node is Range or node is LineEdit or node is TextEdit or node is ItemList or node is Tree

static func prepare(node:Node,point:Vector2,inside:bool):
	if node is Window or (node is CanvasItem and not node.visible):
		return
	if node is Control:
		if node.clip_contents and not covers(node,point):
			return
		if node is ScrollContainer:
			inside = true
			# Without a dead zone the first shaky pixel of a tap cancels the button.
			if node.scroll_deadzone==0:
				node.scroll_deadzone = DEADZONE
		elif inside and node.mouse_filter==Control.MOUSE_FILTER_STOP and not owns_drag(node):
			node.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		prepare(child,point,inside)

static func covers(node:Control,point:Vector2) -> bool:
	var transform := node.get_global_transform_with_canvas()
	return transform.determinant()!=0 and Rect2(Vector2.ZERO,node.size).has_point(transform.affine_inverse()*point)
