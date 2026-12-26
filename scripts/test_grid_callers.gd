extends SceneTree

func _initialize():
	call_deferred("verify")

func item(index:int) -> Dictionary:
	var row := {1:100+index,2:37,3:-1,4:0,7:0,9:3,10:0,11:index}
	return {"name":"Tea","id":37,"db":100+index,"icon":[],"count":3,"source":row,"actions":[]}

func hit(grid:Control,index:int,x:int,y:int):
	var center:Vector2 = grid.get_child(index).get_global_rect().get_center()*1.5
	var point := Vector2(x,y)
	assert(center.distance_to(point)<=1)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point / 1.5
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	root.size = Vector2i(1280,720)
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(1280,720))
	var stock := {"capacity":36,"slots":{4:item(4),5:item(5)},"reload":false}
	ui.shop.show()
	ui.shop.switch_to(1)
	ui.shop.set_inventory(stock,{})
	await process_frame
	await process_frame
	hit(ui.shop.counter.grid,5,1162,199)
	assert(ui.shop.counter.events.pop_front().row[1]==105)
	ui.shop.hide()
	var warehouse = ui.warehouse
	warehouse.display({"open":true,"owner":9,"hand_label":"0","store_label":"0",
		"can_move":true,"bag":stock,"store":stock},{},"")
	await process_frame
	for site in 2:
		var grid = warehouse.grids[site]
		for index in [4,5]:
			hit(grid,index,768*site+(254 if index==4 else 373),776 if index==4 else 300)
			assert(warehouse.events.pop_front().row[1]==100+index)
	warehouse.hide()
	ui.trade.show()
	ui.trade.state = {"ticket":1}
	ui.trade.set_inventory(stock)
	await process_frame
	hit(ui.trade.inventory,4,435,336)
	assert(ui.trade.events.pop_front().row[1]==104)
	ui.trade.hide()
	ui.stalls.display({"mode":"sell","title":"Tea","listed":[],"items":[{"name":"Tea",
		"id":104,"amount":3,"source":item(4).source,"locked":false}]},{},36)
	await process_frame
	hit(ui.stalls.inventory.grid,4,494,348)
	assert(ui.stalls.events.pop_front().row[1]==104)
	ui.stalls.hide()
	for mode in [0,-1,1,50138]:
		var items := {}
		for i in [0,10,11]:
			items[i] = {"cell":item(i),"inspect":{"id":100+i}}
		ui.crystals.display({"mode":mode,"owner":9,"enabled":false,"capacity":36,
			"slots":{},"products":[],"fee":"","bound":false,"bag":items},{},true)
		await process_frame
		for index in ([0] if mode==50138 else [10,11]):
			hit(ui.crystals.bag,index,1343 if index else 1065,439+140*(index-10) if index else 201)
			assert(ui.crystals.events.pop_front().id==100+index)
		ui.crystals.hide()
	for spec in [[ui.signet,1068,192],[ui.enhance,1063,159],[ui.level_up,1054,200]]:
		var panel = spec[0]
		panel.show()
		panel.state = {"owner":9,"bag":[],"target":{},"stones":{}}
		for i in [0,1]:
			panel.state.bag.append({"index":i,"enabled":true,"name":"Tea","icon":"",
				"count":3,"db":100+i,"row":item(i).source,"key":{}})
		panel.refresh_grid({},{},{"capacity":36})
		await process_frame
		for i in [0,1]:
			hit(panel.bag,i,spec[1],spec[2]+140*i)
			assert(panel.inspections.pop_front().actions[0].intent.id==100+i)
		panel.hide()
	ui.free()
	print("PASS grid caller placement and inspection")
	quit()
