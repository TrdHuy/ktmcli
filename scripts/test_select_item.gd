extends SceneTree

func _initialize():
	start.call_deferred()

func tap(point:Vector2):
	for down in [true,false]:
		var press := InputEventMouseButton.new()
		press.position = point
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		root.push_input(press,true)

func start():
	await verify()
	quit()

func verify():
	var menu = preload("res://src/ui/quick_items.gd").new()
	root.size = Vector2i(1280,720)
	root.add_child(menu)
	menu.layout(Vector2(1280,720))
	menu.show()
	var options := []
	for i in 12:
		options.append({"id":100+i,"name":"Box %d"%i,"binding":i%2,"icon":[1,0,0,32,32]})
	var sheet := ImageTexture.create_from_image(Image.create(1280,1340,false,Image.FORMAT_RGBA8))
	var textures := {"items1":sheet,"hand_skill":sheet,"bag_effects":sheet}
	var data := {"slot":2,"options":options}
	menu.display(data,textures)
	await process_frame
	await process_frame
	var popup = menu.picker
	assert(popup.list.get_child_count()==12 and popup.scroll.get_h_scroll_bar().max_value>popup.scroll.size.x)
	assert(popup.list.get_child(0).icon.region==Rect2(0,0,32,32))
	popup.scroll.scroll_horizontal = 9000
	await process_frame
	tap(popup.list.get_child(11).get_global_rect().get_center())
	assert(not popup.visible and menu.drain()==[{"slot":2,"select":111,"binding":1}])
	menu.display({"slot":1,"options":[]},textures)
	assert(not popup.list.get_child_count() and popup.scroll.scroll_horizontal==0)
	tap(Vector2(1190,471)/1.5)
	assert(not popup.visible and not menu.drain())
	menu.free()
	preload("res://tests/quick_items.gd").run(root,preload("res://src/game/quick_items.gd"),preload("res://src/ui/quick_items.gd"))
	preload("res://tests/token_shop.gd").run(root,preload("res://src/ui/tokens.gd"),preload("res://src/game/shop.gd"),preload("res://src/infra/network/driver/shop.gd"),preload("res://src/infra/network/driver/proto.gd"))
	print("PASS selection strip, scrolling, exact item, empty refresh, cancel and coupons")
