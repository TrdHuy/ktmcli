extends Panel

var info := Button.new()
var remove := Button.new()
var current := {}
var events := []
var delay := -1.0
var opened := -1

func _ready():
	hide()
	z_index = 2
	size = Vector2(200,120)
	for button in [info,remove]:
		add_child(button)
		button.size = Vector2(180,48)
	info.position = Vector2(10,10)
	remove.position = Vector2(10,62)
	info.text = "Thông tin"
	remove.text = "Xóa"
	info.pressed.connect(func():
		events.append({"op":"people","action":"info","role":current[2]})
		hide())
	remove.pressed.connect(func():
		events.append({"op":"friends","action":"remove","db":current[1]})
		hide())

func open(point:Vector2,bounds:Vector2,row:Dictionary):
	current = row
	position = point.clamp(Vector2.ZERO,(bounds-size).max(Vector2.ZERO))
	delay = -1
	opened = Engine.get_process_frames()
	move_to_front()
	show()

func _input(event:InputEvent):
	if not is_visible_in_tree() or opened==Engine.get_process_frames() or delay>=0:
		return
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		if not get_global_rect().has_point(event.position):
			delay = 0.1

func _process(dt:float):
	if delay<0 or not visible:
		return
	delay -= dt
	if delay<=0:
		hide()
