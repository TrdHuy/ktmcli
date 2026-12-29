extends SceneTree

const Menu = preload("res://src/ui/top_functions.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const View = preload("res://src/ui/view.gd")
const Flow = preload("res://src/flow/session_rules.gd")
const SIZE := Vector2(1280,720)

func _initialize():
	verify.call_deferred()

func tap(x:int,y:int):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)/1.5
		event.pressed = down
		root.push_input(event,true)

# Nút ở cột thứ column từ phải sang, hàng thứ row từ dưới lên.
func press(menu:Menu,column:int,row:int):
	var point:Vector2 = menu.get_global_transform()*(menu.size-Menu.CELL/2-Menu.PITCH*Vector2(column,row))*1.5
	tap(roundi(point.x),roundi(point.y))

func toggle(menu:Menu,button:Button):
	var point:Vector2 = button.get_global_rect().get_center()*1.5
	tap(roundi(point.x),roundi(point.y))

func verify():
	preload("res://tests/top_functions.gd").run(root,Menu,Proto)
	var flow := Flow.new()
	flow.phase = "playing"
	var view := View.new()
	root.add_child(view)
	view.startup.hide()
	var menu:Menu = view.top_functions
	var session := {"phase":"playing","role":9,"name":"Test","enabled":true}
	view.show_session(session)
	view.layout(SIZE)
	for button in view.find_children("*","Button",true,false):
		if not menu.is_ancestor_of(button):                  # nút khác chỉ xếp chỗ lúc draw_state, trong bài này chúng còn nằm ở chỗ mặc định
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := OS.get_environment("TOP_ART")
	if path:
		menu.set_art(ImageTexture.create_from_image(Image.load_from_file(path+"/top_functions.png")))
	await process_frame
	# Hai hàng, từ phải sang: chỗ của nút trong khung 2230x1080 của cụm.
	var taps := [[0,0,"shop"],[1,0,"prayer"],[2,0,"welfare"],[3,0,"first_recharge"],[0,1,"rank"],[1,1,"shells"],[2,1,"agenda"]]
	for p in taps:
		press(menu,p[0],p[1])
		var batch := view.drain()
		assert(batch.size()==1,str([p,batch]))
		assert(flow.decide(batch[0])=="top_function" and batch[0].action==p[2],str([p,batch]))
	toggle(menu,menu.fold)
	assert(menu.is_processing() and not menu.fold.visible and not menu.unfold.visible)
	menu._process(0.1)
	view.layout(SIZE)
	assert(is_equal_approx(menu.position.y,(Menu.SHOWN_Y+Menu.HIDDEN_Y)/2*menu.scale.y))
	menu._process(0.1)
	assert(not menu.expanded and menu.unfold.visible)
	press(menu,0,0)
	assert(menu.drain().is_empty())
	session.phase = "loading_region"
	view.show_session(session)
	session.phase = "playing"
	view.show_session(session)
	assert(menu.unfold.visible)
	toggle(menu,menu.unfold)
	menu._process(0.2)
	assert(menu.expanded and menu.fold.visible)
	var data := Proto.encode("activity_icon_state_data",{1:{0:1,1:4,2:3,3:0,4:2}})
	menu.apply(Proto.decode("activity_icon_state_data",data)[1])
	press(menu,0,0)
	assert(menu.drain()==[{"op":"top_function","action":"prayer"}])
	press(menu,2,0)
	assert(menu.drain().is_empty())
	press(menu,1,1)
	assert(menu.buttons[1].hint and menu.drain()==[{"op":"top_function","action":"shells"}])
	menu.apply({1:1,2:1,3:1,4:1})
	press(menu,0,0)
	press(menu,0,1)
	assert(menu.drain()==[{"op":"top_function","action":"prayer"},{"op":"top_function","action":"rank"}])
	session.phase = "guest"
	view.show_session(session)
	assert(menu.expanded and menu.buttons.all(func(button):return button.visible and not button.disabled and not button.hint))
	for dimensions in [SIZE,Vector2(2510,1080),Vector2(960,720)]:
		menu.layout(dimensions,24)
		var edge:float = menu.buttons[0].get_global_rect().end.x
		assert(is_equal_approx(edge,dimensions.x-24-Menu.EDGE*menu.scale.x))
	view.free()
	print("PASS top functions 616, seven taps, partial state reflow, map transition, fold and margins")
	quit()
