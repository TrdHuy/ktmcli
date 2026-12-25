extends CollisionShape2D

const Click = preload("res://game/input/world_click.gd")
var pivot := Vector2(0.5,0.5)
var touches := {}

func _init():
	shape = RectangleShape2D.new()

func fit(extent:Vector2):
	shape.size = extent
	# The sprite's local Y axis points upward in the source scene.
	position = Vector2(extent.x*pivot.x,-extent.y*pivot.y)

func touch(event:InputEventScreenTouch,in_world:bool) -> bool:
	# Caller supplies the hit-test result including UI occlusion on both edges.
	var id := 0 if in_world else -1
	if event.pressed:
		Click.press(touches,event,id)
		return false
	return Click.release(touches,event,id)
