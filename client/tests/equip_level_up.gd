extends RefCounted

static func run(root,model,view,forge):
	var game = model.new()
	var panel = view.new()
	root.add_child(panel)
	var items := {
		"1":{"Name":"Target","Genre":2,"DetailType":6,"Category":0},
		"2":{"Name":"Recipe","Genre":18,"DetailType":0,"Category":0},
		"3":{"Name":"Stone","Genre":18,"DetailType":1,"ParticularType":114,"Category":0,"ItemValue":150},
		"4":{"Name":"First","Genre":4,"DetailType":6,"Category":0},
		"5":{"Name":"Second","Genre":4,"DetailType":6,"Category":0}
	}
	var prices := {"List_Enhance_Value":[{"EnhanceTimes":1,"Value":1000},{"EnhanceTimes":12,"Value":1000}],
		"List_Equip_Type_Rate":[{"EquipType":6,"Value":150},{"EquipType":6,"Value":300}]}
	var upgrades := {"values":prices,"recipes":[{"SourceEquipID":1,"RecipeItemID":2,"ProductEquipID":4,"Fee":10000},
		{"SourceEquipID":1,"RecipeItemID":2,"ProductEquipID":5}]}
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
	assert(not game.allowed(12,items) and not game.allowed(13,items))
	for id in [11,12,13]:
		panel.bag.item_selected.emit(0)
		assert(panel.move.visible)
		panel.move.pressed.emit()
		panel.display(game.tick(state,items,upgrades,panel.drain()))
		if id==11:
			assert(game.add(30,items).contains("gỡ") and not game.allowed(13,items))
		if id==12:
			assert(panel.submit.disabled and panel.estimate.text.contains("88%") and panel.product.text.ends_with("First +1"))
	assert(not panel.submit.disabled and panel.estimate.text.contains("100%"))
	assert(game.quote(items,prices).product[10]==1)
	panel.tabs[1].pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(panel.product.text.ends_with("Second +1"))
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
		assert(game.quote(items,prices).money==pair[1])
	gear[4] = 0
	for i in range(14,28):
		game.add(i,items)
	assert(game.add(28,items).contains("đã đầy"))
	game.remove(0)
	game.add(28,items)
	assert(game.submit(items,prices).order.stones[0]==28)
	panel.recipe.pressed.emit()
	panel.move.pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.slots.is_empty() and game.recipe==-1 and game.target==11 and panel.bag.item_count==18)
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
	panel.display(game.tick(state,items,upgrades,[{"action":"add","id":11},{"action":"add","id":12}]))
	assert(not panel.tabs[0].disabled and panel.tabs[1].disabled and not panel.submit.disabled)
	assert(game.submit(items,prices).order.stones.is_empty())
	panel.target.pressed.emit()
	panel.move.pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.target==-1 and game.recipe==-1 and panel.submit.disabled)
	panel.free()
	print("PASS equipment upgrade, recipes, forge fees, 99/100/120/121, 15 stones, packet and reply 50137")
