extends SceneTree

const Menu = preload("res://ui/contact_menu.gd")
const Team = preload("res://ui/team.gd")

func _initialize():
	verify.call_deferred()

func click(position:Vector2,down:bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = down
	root.push_input(event,true)

func verify():
	var menu = Menu.new()
	root.add_child(menu)
	menu.scale = Vector2.ONE*0.8
	var bounds := Vector2(1280,720)
	menu.open(Vector2(50,50),bounds,{1:21,2:42})
	await process_frame
	await process_frame
	var point:Vector2 = menu.info.get_global_rect().get_center()
	click(point,true)
	menu._process(0.25)
	assert(menu.visible and menu.events.is_empty())
	click(point,false)
	assert(not menu.visible and menu.events.pop_front()=={"op":"people","action":"info","role":42})
	menu.open(Vector2(50,50),bounds,{1:22,2:43})
	await process_frame
	click(Vector2(5,5),true)
	click(Vector2(5,5),false)
	menu._process(0.11)
	assert(not menu.visible and not menu.events)
	menu.open(Vector2(50,50),bounds,{1:21,2:42})
	await process_frame
	click(point,true)
	menu.open(Vector2(50,50),bounds,{1:22,2:43})
	click(point,false)
	assert(menu.events.is_empty())
	menu.free()
	var team = Team.new()
	root.add_child(team)
	team.show()
	team.layout(bounds)
	team.open()
	await process_frame
	for index in [1,1,0]:
		var center:Vector2 = team.tabs[index].get_global_rect().get_center()
		click(center,true)
		click(center,false)
		assert(team.tabs[index].button_pressed and not team.tabs[1-index].button_pressed)
		assert(team.members.visible==(index==0) and team.requests.visible==(index==1))
	team.free()
	print("PASS scaled contact press, delayed outside dismissal and exclusive team tabs")
	quit()
