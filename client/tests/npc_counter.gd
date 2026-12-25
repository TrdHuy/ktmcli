extends RefCounted

class Sample:
	var items := {}
	var slots := {}
	func describe_item(row:Dictionary,amount:int) -> Dictionary:
		return {"source":row,"name":items[str(row[2])].Name,"id":row[2],"db":row[1],
			"count":amount,"color":Color.WHITE,"icon":[]}
	func bag() -> Dictionary:
		return {"capacity":36,"slots":slots}

static func run(panel,driver,model,state,items,funds,stock):
	var field := Sample.new()
	field.items = items.duplicate(true)
	field.items["3141"].DetailType = 1
	var source := []
	for i in stock.size():
		var row:Dictionary = stock[i].source
		row[7] = 0
		row[11] = i
		source.append(row)
		field.slots[i] = field.describe_item(row,row[9])
	var session := {"local_id":9,"shop":driver.snapshot(),"bag_events":[]}
	assert(session.shop.tab[2]==state.tab[2])
	panel.set_inventory(model.counter(field,session,{}),{})
	panel.display(model.view(session.shop,items,funds))
	panel.switch_to(1)
	var desk = panel.counter
	assert(desk.visible and not panel.order.visible and desk.grid.get_child_count()==36)
	desk.grid.get_child(0).pressed.emit()
	var inspect = desk.events.pop_front()
	assert(inspect.op=="inspect_item" and inspect.actions.is_empty())
	desk.grid.get_child(1).pressed.emit()
	var row = desk.events.pop_front()
	assert(row.actions.size()==1 and row.actions[0].label=="Bán")
	var sale = row.actions[0].intent
	assert(driver.request(sale,9,source)==[129,"9:82"])
	assert(driver.request(sale,10,source).is_empty())
	for key in [1,2,3,4,7,9,10,11]:
		source[1][key]+=1
		assert(driver.request(sale,9,source).is_empty())
		source[1][key]-=1
	assert(desk.returns.get_child_count()==1)
	var line = desk.returns.get_child(0)
	assert(line.get_child(1).get_child(1).text=="11 bạc")
	line.get_child(0).pressed.emit()
	assert(desk.events.pop_front().actions.is_empty())
	line.get_child(2).pressed.emit()
	assert(driver.request(desk.events.pop_front(),9)==[128,"9:81:3:9999:-1"])
	field.items["3141"].BindType = 3
	field.items["3141"].Price = 0
	session.shop.tab[8][0][10] = 1
	panel.set_inventory(model.counter(field,session,{}),{})
	desk.grid.get_child(1).pressed.emit()
	assert(desk.events.pop_front().actions.is_empty())
	assert(desk.returns.get_child(0).get_child(1).get_child(1).text=="1 bạc khóa")
	field.slots.clear()
	session.shop = {}
	panel.set_inventory(model.counter(field,session,{}),{})
	assert(desk.grid.get_child(1).disabled and desk.returns.get_child_count()==1)
	panel.switch_to(0)
	buy(panel,model,state,items,funds)
	print("PASS NPC sellability, tooltip, stale selection, binding-based buyback, full-stack request")

static func buy(panel,model,state,items,funds):
	var product:Dictionary = state.duplicate(true)
	product.open = true
	product.tab[4] = 0
	var row:Dictionary = product.tab[3][0]
	row[3] = 4
	row[4] = 1
	row[9] = 15
	row[13] = 0
	row[14] = 3
	panel.display(model.view(product,items,funds))
	panel.select(0)
	panel.show_details()
	var inspect:Dictionary = panel.events.pop_back()
	assert(inspect.row[10]==1 and inspect.row[13]==4 and inspect.row[9]==1 and inspect.row.has(6))
	assert(panel.detail.text.contains("gốc 11") and not panel.buy.disabled)
	panel.input.value = 15
	assert(panel.count==3 and panel.more.disabled and panel.detail.text.contains("Tổng giá: 24"))
	model.update_funds(panel.offers,[0,0,0,0])
	panel.refresh()
	assert(panel.buy.disabled and panel.detail.text.contains("Không đủ"))
	var before:int = panel.events.size()
	panel.confirm()
	assert(panel.events.size()==before)
	panel.cancel.pressed.emit()
	assert(panel.selected==-1 and not panel.order.visible)
	row[10] = 7
	panel.display(model.view(product,items,[0,0,0,0]))
	panel.select(0)
	panel.input.value = 1001
	assert(panel.count==1000 and panel.detail.text.contains("7000 Bang cống"))
	row[10] = 0
	row[11] = 3141
	row[12] = 9
	panel.display(model.view(product,items,[0,0,0,0]))
	panel.select(0)
	panel.input.value = 3
	assert(panel.detail.text.contains("27 Test") and not panel.buy.disabled)
	panel.confirm()
	assert(panel.events.pop_back().count==3 and panel.selected==-1)
	row[2] = -99
	assert(model.view(product,items,funds).offers.is_empty())
	print("PASS NPC quantity input, affordability, limit, discount, guild and item payment")
