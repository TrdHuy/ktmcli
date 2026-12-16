extends RefCounted

static func run(root,model,view,notice,forge):
	var game = model.new()
	var panel = view.new()
	root.add_child(panel)
	var items := {
		"3141":{"Name":"Test","ItemID":3141,"Genre":1,"Category":0,"DetailType":6,"Level":1,"IsArtifact":false},
		"184":{"Name":"Stone","Genre":18,"Category":0,"DetailType":1,"ParticularType":1,"ItemValue":360},
		"3864":{"Name":"Seal","Genre":1,"Category":0,"DetailType":16}
	}
	var prices := {"List_Enhance_Value":[{"EnhanceTimes":1,"Value":400},{"EnhanceTimes":2,"Value":1000}],
		"List_Equip_Type_Rate":[{"EquipType":6,"Value":150},{"EquipType":6,"Value":400}]}
	var upgrades := {"recipes":[],"values":prices}
	var gear := {1:19,2:3141,3:-1,4:0,7:0,9:1,10:0,11:0}
	var stone := {1:33,2:184,3:-1,4:0,7:0,9:3,11:1}
	var probe = model.new()
	probe.target = 19
	probe.stock = {19:gear,33:stone,34:{2:3864},35:{2:-5}}
	assert(probe.requirement(items,prices)=={"money":40,"rate":0})
	assert(probe.quote(items,prices)=={"money":0,"rate":0})
	probe.slots = {0:33,1:34}
	assert(probe.requirement(items,prices)=={"money":40,"rate":100})
	probe.slots[2] = 35
	assert(probe.requirement(items,prices)=={"money":0,"rate":0})
	probe.target = 33
	probe.slots.clear()
	assert(probe.requirement(items,prices)=={"money":0,"rate":0})
	var stock := [gear,stone,{1:44,2:3864,3:-1,4:0,7:0,9:1,11:2}]
	var state := {"windows":[{"name":"UIEnhance","open":true,"args":null}],
		"goods":stock,"bag_events":[],"forge_results":[],"money":39,"locked":40}
	panel.display(game.tick(state,items,upgrades,[]))
	state.windows.clear()
	assert(panel.visible and panel.bag.get_child_count()==3 and panel.slots.get_child_count()==15)
	assert(panel.tabs[0].text=="Dùng bạc khóa" and panel.tabs[0].button_pressed)
	assert(game.submit(state,items,prices).warning.contains("trang bị cần"))
	assert(game.add(44,items).contains("không thể cường hóa"))
	gear[4] = 4
	assert(game.add(19,items).contains("tối đa"))
	gear[4] = 0
	panel.bag.get_child(0).pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.target==19 and game.submit(state,items,prices).warning.contains("Huyền Tinh"))
	assert(game.add(44,items).contains("gỡ"))
	panel.bag.get_child(1).pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(panel.estimate.get_parsed_text().contains("100%") and game.quote(items,prices).money==40)
	panel.submit.pressed.emit()
	var first:Dictionary = game.tick(state,items,upgrades,panel.drain()).order
	assert(first.command==50047 and first.currency==0 and first.stones==[33])
	assert(forge.encode(50047,first)==PackedByteArray([8,19,16,33]))
	for pair in [[35,9],[36,10],[429,119],[432,120]]:
		items["184"].ItemValue = pair[0]
		assert(game.quote(items,prices).rate==pair[1])
		assert(game.submit(state,items,prices).has("order")==(pair[1] in [10,119]))
	items["184"].ItemValue = 360
	state.locked = 39
	assert(game.submit(state,items,prices).warning.contains("bạc khóa"))
	panel.tabs[1].pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.submit(state,items,prices).warning.contains("bạc mang"))
	state.money = 40
	assert(forge.encode(50047,game.submit(state,items,prices).order)==PackedByteArray([8,19,16,33,24,1]))
	var role := {1:9,27:stock}
	assert(not notice.apply(role,"1:7:19:4:1".to_utf8_buffer()))
	assert(not notice.apply(role,"1:9:19:invalid:1".to_utf8_buffer()))
	assert(gear[4]==0 and gear[10]==0)
	assert(forge.result(50047,"-1".to_utf8_buffer()).is_empty())
	state.forge_results = [forge.result(50047,"0".to_utf8_buffer())]
	var failure:Dictionary = game.tick(state,items,upgrades,[])
	assert(not failure.flash and game.slots.is_empty() and game.target==19)
	game.add(33,items)
	assert(notice.apply(role,"1:9:19:1:1".to_utf8_buffer()))
	assert(gear[4]==1 and gear[10]==1)
	state.forge_results = [forge.result(50047,"1".to_utf8_buffer())]
	# A successful reply can arrive after the bag entry was replaced.
	stock[0] = stock[0].duplicate(true)
	gear = stock[0]
	var success:Dictionary = game.tick(state,items,upgrades,[])
	assert(success.flash and game.slots.is_empty() and game.target==19)
	assert(is_same(game.stock[19],stock[0]))
	panel.display(success)
	assert(panel.target.entry.name=="Test +1")
	state.forge_results.clear()
	for i in 16:
		stock.append({1:100+i,2:184,3:-1,4:0,7:0,9:1,11:10+i})
	game.sync(stock,items)
	for i in 15:
		assert(game.add(100+i,items).is_empty())
	assert(game.add(115,items).contains("đã đầy"))
	panel.display({"view":game.view(items,prices)})
	panel.slots.get_child(2).pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(game.slots.size()==14 and game.add(115,items).is_empty() and game.slots[2]==115)
	panel.close.pressed.emit()
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	assert(not game.opened and not panel.visible)
	state.windows = [{"name":"UIEnhance","open":true,"args":[1000]}]
	panel.display(game.tick(state,items,upgrades,[]))
	panel.bag.get_child(0).pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,upgrades,panel.drain()))
	panel.submit.pressed.emit()
	var special:Dictionary = game.tick(state,items,upgrades,panel.drain())
	assert(special.order.stones.is_empty() and special.order.currency==0)
	panel.submit.pressed.emit()
	gear[4] += 1
	var stale:Dictionary = game.tick(state,items,upgrades,panel.drain())
	assert(not stale.has("order") and stale.view.target.db==19)
	state.windows = [{"name":"UIEnhance","open":false}]
	assert(game.tick(state,items,upgrades,[]).close and not game.free_mode)
	panel.free()
	print("PASS enhancement fee, raw odds 9/10/119/120, silver, 15 slots, 163 and 50047")

static func confirm(panel):
	var info:Dictionary = panel.inspections.pop_front()
	assert(info.op=="inspect_item" and info.actions.size()==1)
	var order:Dictionary = info.actions[0].intent
	assert(order.id==info.row[1] and order.key[1]==info.row[2])
	assert(info.actions[0].label==("Đặt lên" if order.action=="add" else "Tháo xuống"))
	panel.events.append(order)
