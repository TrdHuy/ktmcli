extends RefCounted

static func run(root,model,view,forge):
	var game = model.new()
	var panel = view.new()
	root.add_child(panel)
	var items := {
		"1":{"Name":"Target","Genre":2,"DetailType":6,"Category":0},
		"2":{"Name":"Recipe","Genre":18,"DetailType":0,"Category":0},
		"3":{"Name":"Stone","Genre":18,"DetailType":1,"ParticularType":114,"Category":0,"ItemValue":150},
		"4":{"Name":"First","Series":4,"Genre":4,"DetailType":6,"Category":0},
		"5":{"Name":"Second","Genre":4,"DetailType":6,"Category":0}
	}
	var prices := {"List_Enhance_Value":[{"EnhanceTimes":1,"Value":1000},{"EnhanceTimes":12,"Value":1000}],
		"List_Equip_Type_Rate":[{"EquipType":6,"Value":150},{"EquipType":6,"Value":300}]}
	var upgrades := {"values":prices,"recipes":[{"SourceEquipID":1,"RecipeItemID":2,"ProductEquipID":4,"Fee":10000},
		{"SourceEquipID":1,"RecipeItemID":2,"ProductEquipID":5,"Fee":50000}]}
	var gear := {1:11,2:1,3:-1,4:1,7:0,9:1,11:0}
	var recipe := {1:12,2:2,3:-1,4:0,7:0,9:1,11:1}
	var stock := [gear,recipe]
	for i in 16:
		stock.append({1:13+i,2:3,3:-1,4:0,7:0,9:4,11:2+i})
	stock.append({1:30,2:1,3:-1,4:0,7:0,9:1,11:18})
	var state := {"windows":[{"name":"UIEquipLevelUp","open":true}],"goods":stock,"bag_events":[],"forge_results":[]}
	panel.display(game.tick(state,items,upgrades,[]))
	state.windows.clear()
	assert(panel.visible and panel.submit.disabled and panel.tabs[0].disabled and panel.tabs[1].disabled)
	panel.product.pressed.emit()
	assert(panel.inspections.is_empty())
	assert(not game.allowed(12,items) and not game.allowed(13,items))
	panel.bag.get_child(2).pressed.emit()
	assert(panel.inspections.pop_front().actions.is_empty())
	for id in [11,12,13]:
		choose(panel,panel.bag.get_child(id-11),"Đặt lên")
		panel.display(game.tick(state,items,upgrades,panel.drain()))
		if id==11:
			assert(game.add(30,items).contains("gỡ") and not game.allowed(13,items))
		if id==12:
			assert(panel.submit.disabled and panel.estimate.text.contains("88%") and panel.product.entry.name=="First +1")
	assert(not panel.submit.disabled and panel.estimate.text.contains("100%"))
	assert(game.quote(items,prices).product[10]==1)
	assert(panel.product.mouse_filter!=Control.MOUSE_FILTER_IGNORE and not panel.product.disabled)
	panel.product.pressed.emit()
	var preview:Dictionary = panel.inspections.pop_front()
	assert(preview.op=="inspect_item" and preview.get("actions",[]).is_empty() and panel.drain().is_empty())
	assert(preview.row[2]==4 and preview.row[4]==1 and preview.row[10]==1 and preview.row[12]==100 and preview.row[13]==4)
	# Phí ghi trên bảng là phí của công thức đang chọn, cộng phần theo cấp cường hóa (KiemTheMobile#354).
	assert(panel.details.text=="1 Vạn 150")
	panel.tabs[1].pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(panel.details.text=="5 Vạn 150")
	assert(panel.product.entry.name=="Second +1")
	panel.product.pressed.emit()
	assert(panel.inspections.pop_front().row[2]==5 and panel.drain().is_empty())
	panel.submit.pressed.emit()
	var order:Dictionary = game.tick(state,items,upgrades,panel.drain()).order
	assert(order.command==50137 and order.stones==[13] and order.product==5)
	assert(forge.encode(50137,order)==PackedByteArray([8,11,16,12,24,13,32,5]))
	for pair in [[149,99],[150,100],[420,120],[434,121]]:
		items["3"].ItemValue = pair[0]
		assert(game.quote(items,prices).rate==pair[1])
		assert(game.submit(items,prices).has("order")== (pair[1]>=100 and pair[1]<=120))
	assert(game.submit(items,prices).warning.contains("lãng phí"))
	for pair in [[0,0],[1,150],[12,210],[13,210],[14,150],[16,150]]:
		gear[4] = pair[0]
		assert(game.quote(items,prices).money==50000+pair[1])
	gear[4] = 0
	for i in range(14,28):
		game.add(i,items)
	assert(game.add(28,items).contains("đã đầy"))
	game.remove(0)
	game.add(28,items)
	assert(game.submit(items,prices).order.stones[0]==28)
	var untouched := stock.duplicate(true)
	choose(panel,panel.recipe,"Tháo xuống")
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.slots.is_empty() and game.recipe==-1 and game.target==11 and panel.state.bag.size()==3)
	# Removing the recipe reproduces Unity's empty grid slots, not a real inventory loss.
	assert(stock==untouched and not panel.bag.get_child(1).disabled and panel.bag.get_child(17).disabled)
	assert(not panel.bag.get_child(2).disabled and not game.allowed(28,items))
	game.add(12,items)
	state.bag_events.append({})
	recipe[9] = 0
	game.tick(state,items,upgrades,[])
	assert(game.recipe==-1 and game.target==11)
	state.forge_results.append(forge.result(50137,PackedByteArray()))
	panel.display(game.tick(state,items,upgrades,[]))
	assert(not panel.visible and not game.opened)
	state.forge_results.clear()
	state.windows = [{"name":"UIEquipLevelUp","open":true}]
	recipe[9] = 1
	upgrades.recipes.pop_back()
	panel.display(game.tick(state,items,upgrades,[]))
	state.windows.clear()
	assert(panel.state.bag.size()==19 and not panel.bag.get_child(17).disabled)
	for i in 2:
		choose(panel,panel.bag.get_child(i),"Đặt lên")
		panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(not panel.tabs[0].disabled and panel.tabs[1].disabled and not panel.submit.disabled)
	assert(game.submit(items,prices).order.stones.is_empty())
	assert(panel.tabs[0].button_pressed and game.choice==0 and panel.details.text=="1 Vạn")
	choose(panel,panel.bag.get_child(2),"Đặt lên")
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	panel.submit.pressed.emit()
	recipe[9] = 2
	var stale:Dictionary = game.tick(state,items,upgrades,panel.drain())
	assert(not stale.has("order") and stale.view.recipe.count==2)
	panel.display(stale)
	choose(panel,panel.target,"Tháo xuống")
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.target==-1 and game.recipe==-1 and panel.submit.disabled)
	assert(panel.bag.get_child(2).disabled and stock[2][9]==4 and not panel.bag.get_child(1).disabled)
	panel.close.pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	state.windows = [{"name":"UIEquipLevelUp","open":true}]
	panel.display(game.tick(state,items,upgrades,[]))
	assert(not panel.bag.get_child(2).disabled and panel.state.bag.size()==19)
	state.local_id = 22
	state.windows.clear()
	assert(game.tick(state,items,upgrades,[]).close)
	panel.free()
	print("PASS equipment upgrade, recipes, forge fees, 99/100/120/121, 15 stones, packet and reply 50137")

static func choose(panel,button:Button,caption:String):
	button.pressed.emit()
	var tip:Dictionary = panel.inspections.pop_front()
	assert(tip.op=="inspect_item" and tip.actions.size()==1 and tip.actions[0].label==caption)
	var action:Dictionary = tip.actions[0].intent
	assert(action.op=="level_up_item" and action.id==tip.row[1])
	panel.events.append(action)
