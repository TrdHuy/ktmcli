extends Button

var hint := false:
	set(value):
		if hint!=value:
			hint = value
			queue_redraw()

func _draw():
	if hint:
		var center := Vector2(size.x-6,6)
		draw_circle(center,6,Color("ffe5ac"))
		draw_circle(center,4.5,Color("d82c27"))

func change(action:int):
	match action:
		0,1,2,3,4:
			visible = action!=1
			disabled = action in [1,3]
			hint = action==4
