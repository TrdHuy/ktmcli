extends SceneTree

const Menu = preload("res://src/ui/top_functions.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")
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
	var path := OS.get_environment("TOP_ART")
	if path:
		menu.set_art(ImageTexture.create_from_image(Image.load_from_file(path+"/top_functions.png")))
	await process_frame
	var taps := [[1620,175,"shop"],[1512,175,"prayer"],[1405,175,"welfare"],[1297,175,"first_recharge"],
		[1620,76,"rank"],[1512,76,"shells"],[1405,76,"agenda"]]
	for p in taps:
		tap(p[0],p[1])
		var batch := view.drain()
		assert(batch.size()==1,str([p,batch]))
		assert(flow.decide(batch[0])=="top_function" and batch[0].action==p[2])
	tap(1607,265)
	assert(menu.is_processing() and not menu.fold.visible and not menu.unfold.visible)
	menu._process(0.1)
	view.layout(SIZE)
	assert(is_equal_approx(menu.position.y,-68*menu.scale.y))
	menu._process(0.1)
	assert(not menu.expanded and menu.unfold.visible)
	tap(1620,175)
	assert(menu.drain().is_empty())
	session.phase = "loading_region"
	view.show_session(session)
	session.phase = "playing"
	view.show_session(session)
	assert(menu.unfold.visible)
	tap(1607,38)
	menu._process(0.2)
	assert(menu.expanded and menu.fold.visible)
	var data := Proto.encode("activity_icon_state_data",{1:{0:1,1:4,2:3,3:0,4:2}})
	menu.apply(Proto.decode("activity_icon_state_data",data)[1])
	tap(1620,175)
	assert(menu.drain()==[{"op":"top_function","action":"prayer"}])
	tap(1405,175)
	assert(menu.drain().is_empty())
	tap(1512,76)
	assert(menu.buttons[1].hint and menu.drain()==[{"op":"top_function","action":"shells"}])
	menu.apply({1:1,2:1,3:1,4:1})
	tap(1620,175)
	tap(1620,76)
	assert(menu.drain()==[{"op":"top_function","action":"prayer"},{"op":"top_function","action":"rank"}])
	session.phase = "guest"
	view.show_session(session)
	assert(menu.expanded and menu.buttons.all(func(button):return button.visible and not button.disabled and not button.hint))
	for dimensions in [SIZE,Vector2(2510,1080),Vector2(960,720)]:
		menu.layout(dimensions,24)
		var edge:float = menu.buttons[0].get_global_rect().end.x
		assert(is_equal_approx(edge,dimensions.x-24-294*menu.scale.x))
	view.free()
	print("PASS top functions 616, seven taps, partial state reflow, map transition, fold and margins")
	quit()
