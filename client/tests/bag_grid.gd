extends RefCounted

static func run(root,shop,request,stones,exchange,seller):
	var records := {"10":{"Name":"A","IsEquip":true,"Price":30,"BindType":0},
		"11":{"Name":"B","IsEquip":false,"Price":2,"BindType":0}}
	var gear := {1:2,2:10,3:-1,4:0,7:0,9:1,10:0,11:3}
	var stone := {1:8,2:11,3:-1,4:0,7:0,9:4,10:0,11:0}
	var extra := {1:1,2:11,3:-1,4:0,7:0,9:2,10:0,11:2}
	var goods := [gear,null,{1:7,2:11,3:-1,7:1,9:1},{1:3,2:11,3:1,9:1},
		{1:4,2:11,3:-1,9:0},{1:5,2:11,3:-1,9:1,11:-1},{1:6,2:9,3:-1,9:1},stone]
	var rows = shop.stock(goods,records,false)
	assert(rows.size()==2 and rows[0].id==8 and rows[1].id==2)
	var submit = request.new()
	submit.open({"command":50079,"required":true,"tag":"t","title":"T","message":"M","detail":"D"},goods,records)
	assert(submit.view().bag[0].source==stone and submit.view().bag[3].source==gear)
	submit.put(2)
	submit.put(8)
	assert(submit.view().bag.is_empty())
	var crystals = stones.new()
	crystals.resources = records
	crystals.stones = {11:records["11"]}
	crystals.sync({"money":1,"locked":2,"goods":goods})
	assert(crystals.stock.keys()==[8,2])
	crystals.slots[0] = stone
	var trade = exchange.new()
	var stall = seller.new()
	root.add_child(trade)
	root.add_child(stall)
	trade.set_inventory(trade_grid(rows))
	stall.display({"mode":"sell","title":"Store","items":rows,"listed":[rows[1]]})
	trade.state.ticket = 22
	trade.show()
	trade.inventory.get_child(3).get_child(0).pressed.emit()
	var action = trade.events.pop_front().actions[0].intent
	assert(trade.item_warning(action).is_empty())
	stall.inventory.select(1)
	stall.price.value = 100
	assert(not stall.post.disabled)
	var reduced := stone.duplicate()
	reduced[9] = 3
	var refreshed := [extra,gear,reduced]
	submit.sync(refreshed)
	crystals.sync({"money":1,"locked":2,"goods":refreshed})
	assert(submit.view().bag.keys()==[2] and submit.view().bag[2].source==extra)
	assert(submit.submit().rows[0][9]==3 and crystals.slots[0][9]==3)
	submit.remove(0)
	assert(submit.view().bag[0].source==reduced and submit.view().bag[2].source==extra)
	submit.put(8)
	gear[7] = 1
	reduced[3] = 100
	rows = shop.stock(refreshed,records,false)
	trade.set_inventory(trade_grid(rows))
	stall.set_inventory(rows)
	assert(trade.state.bag.slots.size()==1 and not trade.item_warning(action).is_empty())
	assert(stall.items.size()==1 and stall.post.disabled and stall.listed.size()==1)
	stall.post.pressed.emit()
	trade.inventory.get_child(3).get_child(0).pressed.emit()
	assert(stall.events.is_empty() and trade.events.is_empty())
	submit.sync(refreshed)
	crystals.sync({"money":1,"locked":2,"goods":refreshed})
	assert(submit.view().placed.is_empty() and submit.submit().has("warning"))
	assert(crystals.slots.is_empty() and crystals.stock.keys()==[1])
	submit.sync(null)
	assert(submit.view().bag.is_empty())
	trade.free()
	stall.free()
	print("PASS bag grid ordering, transfer, staged items, stale exchange and stall actions")

static func trade_grid(rows:Array) -> Dictionary:
	var slots := {}
	for row in rows:
		slots[row.source[11]] = {"name":row.name,"source":row.source,"id":row.source[2],"icon":[],"count":row.amount}
	return {"slots":slots,"capacity":4}
