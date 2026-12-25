extends SceneTree

func _initialize():
	verify.call_deferred()

func tap(control:Control):
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.position = control.get_global_rect().get_center()
		root.push_input(mouse,true)

func verify():
	var ui := preload("res://src/ui/guild.gd").new()
	root.add_child(ui)
	ui.show()
	ui.layout(root.get_visible_rect().size)
	var home := {"info":{2:"A",3:1,4:1,5:1,6:0,8:65,10:42,11:"",12:"B"},
		"rank":2,7:"123",9:"0",10:"42","silver":12000}
	ui.receive(home)
	await process_frame
	assert("numbers" in ui)
	var box = ui.numbers.dialog
	for row in [[2,"profit",50,100],[1,"withdraw",1,42]]:
		tap(ui.tools.get_child(row[0]))
		assert(box.visible and box.low==row[2] and box.high==row[3] and box.edit.text==str(row[2]))
		tap(box.cancel)
		assert(not ui.events and not box.visible)
		tap(ui.tools.get_child(row[0]))
		tap(box.more)
		tap(box.accept)
		assert(ui.events.pop_front()=={"op":"guild","action":row[1],"value":row[2]+1,"confirmed":true})
	tap(ui.tools.get_child(0))
	tap(ui.donation)
	assert(box.visible and box.edit.text=="1" and box.high==12000)
	box.edit.text = "11000"
	tap(box.accept)
	assert(not ui.events and ui.donation.text=="1 Vạn 1000" and not ui.send.disabled)
	tap(ui.send)
	assert(box.visible and box.title.text=="Cống hiến" and not box.edit.visible)
	assert(box.content.text=="Xác nhận cống hiến 1 Vạn 1000 bạc vào Bang quỹ?")
	tap(ui.donation)
	assert(box.visible and not ui.events)
	tap(box.cancel)
	assert(not box.visible and not ui.events and not ui.donation.disabled)
	tap(ui.send)
	tap(box.accept)
	assert(ui.events.pop_front()=={"op":"guild","action":"donate","confirmed":true,"value":11000})
	ui.receive({"donated":11123,"amount":"1 Vạn 1123","silver":1000})
	assert(ui.donation.text=="0" and ui.send.disabled)
	ui.receive({"donated":12123,"amount":"1 Vạn 2123","silver":0})
	tap(ui.donation)
	assert(ui.donation.disabled and ui.send.disabled and not box.visible and not ui.events)
	ui.cancel_edit()
	ui.events.clear()
	ui.receive(home)
	ui.edit("withdraw")
	ui.receive(home.merged({"update":true},true))
	assert(not box.visible and not ui.events)
	ui.receive(home.merged({"update":true,"rank":0},true))
	ui.edit("profit")
	assert(not box.visible)
	ui.edit("quit")
	assert(not box.visible)
	ui.receive(home.merged({"update":true,"family_rank":1},true))
	await process_frame
	tap(ui.tools.get_child(4))
	assert(box.visible and box.title.text=="Thông báo" and box.content.text=="Xác nhận rời gia tộc khỏi bang?")
	tap(box.cancel)
	assert(not box.visible and ui.panel.visible and not ui.events)
	tap(ui.tools.get_child(4))
	ui.receive(home.merged({"update":true,"family_rank":0},true))
	box.accept.pressed.emit()
	assert(not box.visible and ui.panel.visible and not ui.events)
	ui.receive(home.merged({"update":true,"family_rank":1},true))
	await process_frame
	tap(ui.tools.get_child(4))
	tap(box.accept)
	assert(not ui.panel.visible and ui.events==[{"op":"guild","action":"quit","confirmed":true}])
	ui.free()
	print("PASS guild treasury number limits, role guard, cancellation and two-stage donation")
	quit()
