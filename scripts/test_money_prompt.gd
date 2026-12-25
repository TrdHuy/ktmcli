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
	var warehouse := preload("res://src/ui/warehouse.gd").new()
	var trade := preload("res://src/ui/trade.gd").new()
	for owner in [warehouse,trade]:
		root.add_child(owner)
		owner.show()
		owner.position = (root.get_visible_rect().size-owner.size)/2
		assert("popup" in owner)
		var box = owner.popup.dialog
		if owner==warehouse:
			warehouse.state = {"money":7,"silver":9}
			warehouse.money(-1)
			assert(box.low==1 and box.high==9 and box.edit.text=="1")
		else:
			trade.available = 7
			trade.state = {"ticket":1,"partner":4}
			trade.input_money()
			assert(box.low==0 and box.high==7 and box.edit.text=="0")
		await process_frame
		assert(box.visible and box.panel.get_global_rect().get_center()==root.get_visible_rect().get_center())
		tap(box.cancel)
		assert(not box.visible and owner.events.is_empty())
		if owner==warehouse:
			warehouse.money(1)
		else:
			trade.input_money()
		box.edit.text = "3.5"
		box.edit.text_changed.emit(box.edit.text)
		tap(box.accept)
		assert(box.visible and owner.events.is_empty())
		box.edit.text = "5"
		box.edit.text_changed.emit(box.edit.text)
		tap(box.less)
		tap(box.accept)
		assert(not box.visible and owner.events.size()==1)
		var row:Dictionary = owner.events.pop_front()
		assert(row.amount==4 and row.action==("money" if owner==warehouse else 7))
		if owner==warehouse:
			warehouse.money(-1)
		else:
			trade.input_money()
		owner.hide()
		assert(not box.visible)
		owner.free()
	print("PASS local currency dialogs, cancel, validation, explicit accept and owner dismissal")
	quit()
