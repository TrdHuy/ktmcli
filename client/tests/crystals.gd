extends RefCounted

static func run(root,Model,PanelType,Forge,items:Dictionary):
	var panel = PanelType.new()
	root.add_child(panel)
	var stones := [{1:91,2:183,3:-1,4:0,7:0,9:1,10:0,11:10},{1:92,2:183,3:-1,4:0,7:0,9:1,10:1,11:11}]
	var cloak := {1:70,2:3619,3:-1,4:0,6:"",7:0,9:1,10:1,11:0}
	var goods := [cloak]+stones
	var state := {"local_id":9,"goods":goods,"money":500,"locked":500}
	var mixer = Model.new()
	assert(mixer.configure("UICrystalStoneSynthesis",[],items,{}))
	mixer.sync(state)
	panel.display(mixer.view(items))
	assert(panel.slots.size()==15 and panel.products.size()==2 and panel.payments[1].button_pressed)
	panel.bag.get_child(0).pressed.emit()
	assert(not panel.events.pop_front().actions)
	for i in [10,11]:
		panel.bag.get_child(i).pressed.emit()
		var event:Dictionary = panel.events.pop_front()
		assert(event.op=="inspect_item" and event.actions[0].label=="Đặt lên")
		var add:Dictionary = event.actions[0].intent
		assert(mixer.current(add,9,goods) and not mixer.current(add,8,goods))
		var changed := goods.duplicate(true)
		changed[i-9][2] = 184
		assert(not mixer.current(add,9,changed))
		assert(mixer.add(mixer.stock[add.id])=="")
		panel.display(mixer.view(items))
		assert(panel.bag.get_child(i).disabled and not panel.slots[i-10].disabled)
	panel.submit.pressed.emit()
	var submit:Dictionary = panel.events.pop_front()
	assert(mixer.current(submit,9,goods) and not mixer.current(submit,9,[cloak,stones[0]]))
	assert(Forge.encode(50048,mixer.order(500,500))==PackedByteArray([8,91,8,92]))
	assert(panel.fee.text=="20" and panel.chances[0].text.ends_with("%"))
	inspect_products(panel)
	panel.payments[0].pressed.emit()
	mixer.bound = panel.events.pop_front().bound
	assert(not mixer.current(submit,9,goods))
	# The locked input selects a locked product ID. Preview binding follows payment.
	var quote:Dictionary = mixer.view(items)
	assert(quote.products[0].source[10]==0 and items[str(quote.products[0].id)].BindType==1)
	for i in 2:
		panel.slots[i].pressed.emit()
		var remove:Dictionary = panel.events.pop_front().actions[0].intent
		assert(remove.action=="remove" and mixer.current(remove,9,goods))
		mixer.remove(remove.id)
		assert(not mixer.current(remove,9,goods))
		panel.display(mixer.view(items))
	assert(panel.fee.text=="10" and mixer.order(500,500).has("warning"))
	mixer.complete()
	panel.display(mixer.view(items))
	assert(panel.fee.text=="0" and not panel.products[0].entry)
	inspect_products(panel)
	var refine = Model.new()
	assert(refine.configure("UIEquipRefineToFS",null,items,{}))
	refine.sync(state)
	panel.display(refine.view(items))
	assert(panel.submit.disabled and panel.products[0].entry.count==0)
	assert(refine.add(cloak)=="")
	panel.display(refine.view(items))
	assert(not panel.submit.disabled and panel.products[0].entry.count==153)
	inspect_products(panel)
	panel.slots[0].pressed.emit()
	assert(panel.events.pop_front().actions[0].label=="Gỡ xuống")
	refine.remove(0)
	assert(not refine.view(items).enabled)
	assert(refine.add(cloak)=="")
	refine.complete()
	# Original ClearData leaves the button enabled but still warns on empty submit.
	assert(refine.view(items).enabled and refine.order(0,0).warning=="Hãy đặt vào trang bị!")
	var split = Model.new()
	assert(split.configure("UISplitCrystalStone",[10,80],items,{}))
	var stone := {1:94,2:192,3:-1,4:0,7:0,9:1,10:0,11:2}
	assert(split.add(stone)=="")
	panel.display(split.view(items))
	assert(panel.slots.size()==1 and panel.products.size()==15)
	assert(panel.products[0].entry.source[10]==1 and panel.products[0].entry.count>1)
	inspect_products(panel)
	split.remove(0)
	assert(split.view(items).products and split.order(0,0).has("warning"))
	split.complete()
	assert(not split.view(items).products)
	var gear = Model.new()
	var prices := {"List_Enhance_Value":[{"EnhanceTimes":10,"Value":10000000}],"List_Equip_Type_Rate":[]}
	var equipment := {1:73,2:3737,3:-1,4:10,7:0,9:1,10:0,11:3}
	assert(gear.configure("UISplitEquipCrystalStones",[10,80],items,prices))
	state.goods = [equipment]
	gear.sync(state)
	assert(gear.add(equipment)=="")
	var board:Dictionary = gear.view(items)
	assert(board.products and board.slots.has(0) and gear.order(0,0).currency==-1)
	panel.display(board)
	inspect_products(panel)
	gear.complete()
	gear.sync(state)
	board = gear.view(items)
	assert(not board.products and board.slots.has(0))
	equipment[4] = 0
	gear.sync(state)
	assert(gear.order(0,0).warning.contains("cấp 10"))
	panel.free()
	print("PASS crystal board, tooltips, bag identity, previews, binding, cleared panels")

static func inspect_products(panel):
	for button in panel.products:
		assert(button.mouse_filter!=Control.MOUSE_FILTER_IGNORE)
		button.pressed.emit()
		if button.entry:
			var event:Dictionary = panel.events.pop_front()
			assert(event.op=="inspect_item" and event.row==button.entry.source)
			assert(event.get("actions",[]).is_empty())
		assert(panel.events.is_empty())
