extends SceneTree

func _initialize():
	call_deferred("run")

func click(point:Vector2):
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = point
		root.push_input(e,true)

func run():
	root.size = Vector2i(1280,720)
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.cover.hide()
	ui.ready_to_play = true
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	assert(not ui.form.visible and not ui.button.visible)
	for action in [ui.settings.leave,ui.settings.outfit]:
		ui.settings.panel.show()
		assert(action.is_visible_in_tree())
		action.pressed.emit()
		assert(not ui.settings.panel.visible)
		assert(ui.settings.events.pop_front().op==("leave" if action==ui.settings.leave else "outfit"))
	ui.quick_items.show()
	ui.bottom.show()
	ui.chat.show()
	ui.layout(Vector2(1280,720))
	ui.network_info(25,1,60,82)
	ui.draw_state({"margin":0})
	var mini = ui.chat.preview
	for i in 25:
		ui.chat.append({1:"Peer",3:str(i),4:5})
	for i in 4:
		await process_frame
	ui.draw_state({"margin":0})
	assert(Vector2(ui.network.get_global_rect().end.x,ui.network.get_global_rect().get_center().y).distance_to(Vector2(1090,11.5))<1)
	assert(not ui.network.get_global_rect().intersects(mini.background.get_global_rect()))
	var vbar = mini.scroll.get_v_scroll_bar()
	assert(vbar.value>0 and vbar.max_value-vbar.value-vbar.page<1.1)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = mini.scroll.get_global_rect().get_center()
	root.push_input(wheel,true)
	await process_frame
	assert(vbar.max_value-vbar.value-vbar.page>1.1)
	ui.chat.append({1:"Peer",3:'<link="ITEM_22">Vật phẩm</link>',4:5,5:[{1:22,2:11}]})
	for i in 4:
		await process_frame
	assert(vbar.value>0 and vbar.max_value-vbar.value-vbar.page<1.1)
	ui.chat.reset()
	ui.chat.append({1:"Peer",3:'<link="ITEM_22">Vật phẩm</link>',4:5,5:[{1:22,2:11}]})
	for i in 4:
		await process_frame
	click(mini.rows[-1].get_global_rect().position+Vector2(150,10))
	var result = ui.drain()
	assert(result==[{"op":"inspect_item","row":{1:22,2:11}}])
	click(Vector2(396,670))
	assert(ui.chat.panel.visible)
	print("PASS populated HUD mini feed, auto-scroll, item hit, launcher and ping location")
	ui.free()
	await process_frame
	quit()
