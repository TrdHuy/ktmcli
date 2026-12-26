extends Panel

var info := Button.new()
var remove := Button.new()
var current := {}
var events := []
var outside := preload("outside_press.gd").new()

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
	link()

func link():
	info.pressed.connect(func():
		events.append({"op":"people","action":"info","role":current[2]})
		hide())
	remove.pressed.connect(func():
		events.append({"op":"friends","action":"remove","db":current[1]})
		hide())

# Hiện bằng khung "Player Interaction Box" của bảng Hảo Hữu dựng từ prefab.
func dress(window:Control):
	for node in get_children():
		node.hide()
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	reparent(window,false)
	var frame:Control = window.at(window.MENU)
	size = frame.size
	frame.reparent(self,false)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.show()
	info = window.press(window.INFO)
	remove = window.press(window.REMOVE)
	link()

func open(point:Vector2,bounds:Vector2,row:Dictionary):
	# Cancel any pressed button before binding a different contact.
	hide()
	current = row
	position = point.clamp(Vector2.ZERO,(bounds-size).max(Vector2.ZERO))
	outside.arm()
	move_to_front()
	show()

func _input(event:InputEvent):
	if is_visible_in_tree():
		outside.inspect(event,get_global_rect())

func _process(dt:float):
	if is_visible_in_tree() and outside.expired(dt):
		hide()
