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
	assert(desk.visible and not panel.buy.visible and desk.grid.get_child_count()==36)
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
	print("PASS NPC sellability, tooltip, stale selection, binding-based buyback, full-stack request")
