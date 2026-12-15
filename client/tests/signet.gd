extends RefCounted

static func run(root,model,view,notice,forge,codec):
	var game = model.new()
	var panel = view.new()
	root.add_child(panel)
	var items := {"3864":{"Name":"Seal","Genre":1,"DetailType":16},"506":{"Name":"Stone","Genre":18,"DetailType":1},
		"4":{"Name":"Other","Genre":4,"DetailType":3},"9":{"Name":"Food","Genre":8,"DetailType":16}}
	var levels := {"1":{"UpgardeExp":20},"2":{"UpgardeExp":20},"3":{"UpgardeExp":30},"4":{"UpgardeExp":0}}
	var seal := {1:53,2:3864,3:-1,7:0,9:1,11:0,14:{0:"1|10",1:"2|3"}}
	var stone := {1:71,2:506,3:-1,7:0,9:3,11:1}
	var stock := [seal,stone,{1:82,2:4,3:-1,7:0,9:1,11:2},{1:83,2:9,3:-1,7:0,9:1,11:3},
		{1:84,2:506,3:-1,7:1,9:1,11:5},{1:85,2:506,3:0,7:0,9:1,11:6}]
	var state := {"windows":[{"name":"UISignetEnhance","open":true}],"goods":stock,"bag_events":[],"forge_results":[]}
	var atlas := ImageTexture.create_from_image(Image.create(1589,1601,false,Image.FORMAT_RGBA8))
	panel.display(game.tick(state,items,levels,[]),{},{"enhance":atlas})
	state.windows.clear()
	assert(panel.visible and panel.bag.get_child_count()==4 and panel.slots.get_child_count()==15)
	assert(game.order().warning.contains("Ngũ Hành Ấn"))
	panel.bag.get_child(3).pressed.emit()
	assert(not panel.inspections.pop_front().actions)
	panel.bag.get_child(2).pressed.emit()
	confirm(panel)
	var failed:Dictionary = game.tick(state,items,levels,panel.drain())
	assert(failed.warning.contains("Chỉ có thể") and not failed.dismiss_item)
	panel.bag.get_child(0).pressed.emit()
	confirm(panel)
	var placed:Dictionary = game.tick(state,items,levels,panel.drain())
	assert(placed.dismiss_item)
	panel.display(placed)
	assert(game.target==53 and game.order().warning.contains("Hồn Thạch"))
	assert(game.add(82,items).contains("Hãy gỡ"))
	panel.bag.get_child(1).pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,levels,panel.drain()))
	assert(panel.estimate.get_parsed_text()=="+1 (10/20) => +3 (0/30)")
	panel.tabs[1].pressed.emit()
	panel.display(game.tick(state,items,levels,panel.drain()))
	assert(panel.estimate.get_parsed_text()=="+2 (3/20) => +3 (13/30)")
	panel.submit.pressed.emit()
	var order:Dictionary = game.tick(state,items,levels,panel.drain()).order
	assert(order.command==50075 and forge.encode(50075,order)==PackedByteArray([8,53,16,71,24,1]))
	assert(forge.result(50075,"-1".to_utf8_buffer()).is_empty() and game.slots.size()==1)
	var role := {27:stock}
	assert(not notice.apply(role,codec.encode("goods_data",{1:99,2:3864})))
	assert(not notice.apply(role,PackedByteArray([8])))
	var changed = codec.encode("goods_data",{1:53,2:3864,3:2,7:1,9:9,10:1,11:3,14:{0:"1|10",1:"3|13"}})
	assert(notice.apply(role,changed))
	assert(seal[10]==1 and seal[3]==-1 and seal[7]==0 and seal[9]==1 and seal[11]==0)
	state.forge_results = [forge.result(50075,"1".to_utf8_buffer())]
	# A successful reply can arrive after the bag entry was replaced.
	stock[0] = stock[0].duplicate(true)
	seal = stock[0]
	var success:Dictionary = game.tick(state,items,levels,[])
	assert(success.flash and game.slots.is_empty() and game.target==53)
	assert(is_same(game.stock[53],stock[0]))
	panel.display(success)
	assert(panel.effect.visible and panel.frames.size()==30)
	panel._process(0.99)
	assert(panel.effect.texture==panel.frames[29])
	panel._process(0.02)
	assert(not panel.effect.visible)
	assert(panel.estimate.get_parsed_text()=="+3 (13/30) => +3 (13/30)")
	state.forge_results.clear()
	for i in 16:
		stock.append({1:100+i,2:506,3:-1,7:0,9:1,11:10+i})
	game.sync(stock,items)
	for i in 15:
		assert(game.add(100+i,items).is_empty())
	assert(game.add(115,items).contains("đã đầy"))
	# Advancing into the final zero-cost row must not index an absent next level.
	assert(game.preview(levels)=="+3 (13/30)")
	panel.display({"view":game.view(items,levels)})
	panel.slots.get_child(3).pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,levels,panel.drain()))
	assert(game.slots.size()==14 and panel.slots.get_child(3).disabled)
	assert(game.add(115,items).is_empty() and game.order().order.stones[3]==115)
	seal[14][1] = "invalid"
	assert(game.preview(levels).is_empty())
	panel.target.pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,levels,panel.drain()))
	# The gear changed after the preview. Reject the old intent, refresh and allow a new removal.
	assert(game.target==53 and panel.estimate.get_parsed_text().is_empty())
	panel.target.pressed.emit()
	confirm(panel)
	panel.display(game.tick(state,items,levels,panel.drain()))
	assert(game.target==-1)
	panel.close.pressed.emit()
	panel.display(game.tick(state,items,levels,panel.drain()))
	assert(not panel.visible and not game.opened)
	panel.free()
	print("PASS signet previews, both modes, 15 slots, 50075 and 428 properties")

static func confirm(panel):
	var info:Dictionary = panel.inspections.pop_front()
	assert(info.op=="inspect_item" and info.actions.size()==1)
	var order:Dictionary = info.actions[0].intent
	assert(order.id==info.row[1] and order.key[1]==info.row[2])
	assert(info.actions[0].label==("Đặt lên" if order.action=="add" else "Tháo xuống"))
	panel.events.append(order)
