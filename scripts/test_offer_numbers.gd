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
	var guild := preload("res://src/ui/guild_land.gd").new()
	root.add_child(guild)
	guild.position = (root.get_visible_rect().size-guild.size)/2
	guild.display({"edit":true,"total":2,"rows":[{2:2,3:"A",5:1,6:3,8:0},{2:5,3:"B",5:3,6:2,8:0}]})
	await process_frame
	tap(guild.change)
	assert("popup" in guild)
	var tax = guild.popup.dialog
	assert(tax.visible and tax.edit.text=="1" and tax.high==5)
	tap(tax.cancel)
	assert(not tax.visible and not guild.events)
	tap(guild.change)
	guild.select(1)
	assert(not tax.visible and not guild.events)
	tap(guild.change)
	await process_frame
	tap(tax.more)
	tap(tax.accept)
	assert(guild.events.pop_front()=={"op":"guild","action":"tax","id":5,"tax":2})
	tap(guild.castle)
	assert(tax.visible and tax.title.text=="Xác nhận" and not tax.edit.visible)
	assert("[B]" in tax.rich.get_parsed_text() and "200 vạn Bạc" in tax.rich.get_parsed_text())
	tap(guild.close)
	assert(tax.visible and guild.visible and not guild.events)
	guild.select(0)
	tax.accept.pressed.emit()
	assert(not guild.events and not tax.visible)
	tap(guild.castle)
	tap(tax.accept)
	assert(guild.events==[{"op":"guild","action":"castle","id":2,"confirmed":true}])
	guild.free()
	var bag := preload("res://src/ui/bag.gd").new()
	root.add_child(bag)
	bag.show()
	var request := {"op":"bag_action","action":"split","item":{"count":6}}
	bag.prompt.ask(request,"Nhập số lượng muốn tách")
	var split = bag.prompt.popup.dialog
	await process_frame
	assert(split.visible and split.edit.text=="1" and split.high==5)
	tap(split.cancel)
	assert(not bag.prompt.visible and not bag.events)
	bag.prompt.ask(request,"Nhập số lượng muốn tách")
	await process_frame
	tap(split.more)
	tap(split.accept)
	assert(bag.events.pop_front()==request.merged({"amount":2,"confirmed":true}))
	bag.free()
	print("PASS territory rate and split stack popup cancellation, stale selection and acceptance")
	quit()
