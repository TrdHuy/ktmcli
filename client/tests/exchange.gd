extends RefCounted

static func run(root,world,menu,service,model,codec):
	var game = world.new()
	var panel = menu.new()
	root.add_child(game)
	root.add_child(panel)
	game.capacity = 14
	game.items = {"37":{"Name":"Food","Icon":"fruit","IconBundleDir":"bag","IsEquip":false}}
	var item := {1:41,2:37,3:-1,4:0,7:0,9:2,10:0,11:3}
	var bound := item.duplicate()
	bound[1] = 42
	bound[10] = 1
	bound[11] = 5
	game.inventory.load_role([bound,item])
	var driver = service.new()
	var peers := {93:{2:"Visitor"}}
	var tips := []
	driver.receive("-10:9:93:1",9,peers,[],tips)
	assert("kiên nhẫn" in tips.pop_front())
	driver.receive("-10:93:9:3",9,peers,[],tips)
	assert("thực hiện thêm" in tips.pop_front())
	driver.receive("7:9:93:1",9,peers,[],tips)
	driver.receive("7:93:9:3",9,peers,[],tips)
	var session := {"trade":driver.snapshot(9,peers),"money":100000}
	panel.display(model.screen(game,session))
	panel.confirm.pressed.emit()
	assert("không tồn tại" in panel.events.pop_front().warning)
	var data := {1:7,2:93,3:9,4:{93:[item],9:[item]},5:{93:119999,9:10000},6:{9:0,93:0}}
	driver.update(codec.encode("exchange_data",data),9)
	session.trade = driver.snapshot(9,peers)
	panel.display(model.screen(game,session))
	assert(panel.offer.get_child_count()==10 and panel.received.get_child_count()==10)
	assert("1 Vạn" in panel.own_money.text and "1 Vạn 1999" in panel.tax.text)
	panel.inventory.get_child(5).get_child(0).pressed.emit()
	var inspect = panel.events.pop_front()
	assert(inspect.op=="inspect_item" and inspect.actions.is_empty() and inspect.row[1]==42)
	panel.received.get_child(0).get_child(0).pressed.emit()
	assert(panel.events.pop_front().actions.is_empty())
	panel.offer.get_child(0).get_child(0).pressed.emit()
	var take = panel.events.pop_front().actions[0].intent
	assert(panel.item_warning(take).is_empty() and driver.request(take,9)==[172,"9:93:6:41"])
	panel.inventory.get_child(3).get_child(0).pressed.emit()
	var put = panel.events.pop_front().actions[0].intent
	assert(panel.item_warning(put).is_empty() and driver.request(put,9)==[172,"9:93:5:41"])
	put.ticket = 6
	assert(panel.item_warning(put) and not driver.request(put,9))
	panel.change.pressed.emit()
	assert(panel.dialog.visible and panel.cash.max_value==100000 and panel.cash.value==0)
	panel.back.pressed.emit()
	assert(not panel.dialog.visible and not panel.events)
	panel.change.pressed.emit()
	panel.cash.get_line_edit().text = "15000"
	panel.accept.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9,session.money)==[172,"9:93:7:15000"])
	panel.change.pressed.emit()
	panel.cash.get_line_edit().text = "100"
	panel.available = 90
	panel.accept.pressed.emit()
	assert("không đủ" in panel.events.pop_front().warning)
	panel.confirm.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9)==[172,"9:93:9:7"])
	assert(panel.change.disabled and panel.finish.disabled)
	assert(not driver.request({"action":7,"amount":0},9))
	data[6][9] = 1
	driver.update(codec.encode("exchange_data",data),9)
	session.trade = driver.snapshot(9,peers)
	panel.display(model.screen(game,session))
	assert(panel.finish.disabled and "Đã xác nhận" in panel.mine.text)
	data[6][93] = 1
	data[4][9] = []
	for i in range(11):
		data[4][9].append(item)
	driver.update(codec.encode("exchange_data",data),9)
	session.trade = driver.snapshot(9,peers)
	panel.display(model.screen(game,session))
	assert("đầy" in panel.events.pop_front().warning and panel.state.mine.slots.size()==10)
	assert(not panel.finish.disabled and "Đã xác nhận" in panel.partner.text)
	panel.finish.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9)==[172,"9:93:11:7"] and panel.finish.disabled)
	assert(driver.outcome(-1,false).contains("của bạn") and driver.outcome(-1001,true).contains("đối phương"))
	panel.cancel.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9)==[172,"9:93:4:7"])
	assert(not panel.visible and panel.item_warning(take))
	panel.free()
	game.free()
	print("PASS exchange 172/173, 10-slot grids, read-only inspection, stale orders, silver, tax and two locks")
