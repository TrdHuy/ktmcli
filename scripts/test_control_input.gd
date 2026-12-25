extends SceneTree

const Menu = preload("res://src/ui/contact_menu.gd")
const Team = preload("res://src/ui/team.gd")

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
	await process_frame
	check_touch(menu,menu,point)
	menu.free()
	var guild = preload("res://src/ui/guild_members.gd").new()
	root.add_child(guild)
	guild.display({"me":99,"rank":1,"members":{1:[],2:[
		{1:42,2:"An",3:1,4:3,5:30,9:"A",11:1},
		{1:43,2:"Bình",3:1,4:3,5:31,9:"B",11:1}
	],3:1,4:1}})
	guild.select(0)
	await process_frame
	await process_frame
	point = guild.options.get_child(0).get_global_rect().get_center()
	click(point,true)
	guild._process(0.25)
	assert(guild.options.visible and guild.events.is_empty())
	click(point,false)
	assert(not guild.options.visible and guild.events.pop_front()=={"op":"people","action":"info","role":42})
	guild.select(0)
	await process_frame
	click(point,true)
	guild.select(1)
	click(point,false)
	assert(guild.events.is_empty() and guild.selected[1]==43)
	await process_frame
	check_touch(guild,guild.options,point)
	assert(guild.selected.is_empty() and guild.events.is_empty())
	guild.free()
	print("PASS guild and friends hold, release A, cancel A to B and dismiss after outside touch")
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

func check_touch(panel:Control,popup:Control,point:Vector2):
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = true
	panel._input(touch)
	panel._process(0.25)
	assert(popup.visible)
	touch.position = Vector2(5,5)
	touch.pressed = false
	panel._input(touch)
	panel._process(0.11)
	assert(popup.visible)
	touch.pressed = true
	panel._input(touch)
	panel._process(0.09)
	assert(popup.visible)
	panel._process(0.02)
	assert(not popup.visible)
