extends SceneTree

func _initialize():
	verify.call_deferred()

func tap(node:Control):
	for down in [true,false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = node.get_global_rect().get_center()
		button.pressed = down
		root.push_input(button,true)

func npc():
	var ui = preload("res://src/ui/shop.gd").new()
	root.add_child(ui)
	ui.position = (root.get_visible_rect().size-ui.size)/2
	ui.display({"open":true,"currency":1,"name":"Cửa hàng","offers":[{"name":"Thuốc","price":5,
		"unit_text":"5","guild_cost":0,"shop":{"listing":{11:0}},"discount":false,
		"maximum":4,"id":7,"source":{2:80},"exists":true}]})
	ui.select(0)
	return ui

func token():
	var ui = preload("res://src/ui/tokens.gd").new()
	root.add_child(ui)
	ui.show()
	var driver = preload("res://src/infra/network/driver/shop.gd").new()
	var raw := {1:[{1:"A",2:30,3:[{1:7,2:80,3:3,4:1,9:60,12:101,13:0,14:4}],4:2,5:40}]}
	driver.receive(50043,preload("res://src/infra/network/driver/proto.gd").encode("token_shop",raw),{})
	var items := {"80":{"Name":"Thuốc","Price":18000}}
	var data:Dictionary = preload("res://src/game/shop.gd").catalog(driver.take_catalog(),items,[0,0,900,10],[])
	ui.open(data,{})
	ui.panel.position = (root.get_visible_rect().size-ui.panel.size)/2
	ui.select(0)
	return ui

func verify():
	for special in [false,true]:
		var ui = token() if special else npc()
		var field = ui.count if special else ui.input
		var buy = ui.purchase if special else ui.buy
		await process_frame
		tap(ui.more)
		assert(field.value==2)
		tap(field)
		await process_frame
		assert("dialog" in field and field.dialog.visible)
		var dialog = field.dialog
		assert(dialog.edit.text=="1" and dialog.high==4 and dialog.low==1)
		tap(ui.more)
		ui.confirm()
		assert(ui.events.is_empty() and dialog.visible)
		tap(dialog.cancel)
		assert(field.value==2 and not dialog.visible and ui.events.is_empty())
		tap(field)
		await process_frame
		dialog.edit.text = "20"
		dialog.edit.text_changed.emit("20")
		assert(dialog.edit.text=="4")
		tap(dialog.less)
		tap(dialog.accept)
		assert(not dialog.visible and field.value==3 and ui.events.is_empty())
		tap(field)
		await process_frame
		assert(dialog.edit.text=="1")
		if special:
			ui.item.maximum = 1
		else:
			ui.offers[0].maximum = 1
		tap(dialog.more)
		tap(dialog.accept)
		assert(ui.events.pop_front().text=="Số tiền mang theo không đủ!")
		if special:
			ui.item.maximum = 4
		else:
			ui.offers[0].maximum = 4
		ui.refresh()
		tap(field)
		await process_frame
		ui.hide()
		assert(not dialog.visible)
		assert(ui.events.all(func(action):return action.get("action")=="close"))
		ui.events.clear()
		ui.show()
		await process_frame
		tap(buy)
		var action = ui.events.pop_front()
		assert(action.op=="shop" and action.count==3 and action.id==7)
		assert(action.action==("purchase" if special else "buy"))
		ui.free()
	print("PASS quantity popup, initial value, cancellation, live funds, focus shield and explicit purchase")
	quit()
