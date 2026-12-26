# Cửa hàng, Kỳ Trân Các, gian hàng và giao dịch.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_tokens,
		check_checkout,
		check_packs,
		check_stalls,
		check_browse,
		check_trade,
		check_exchange,
		check_merchant,
		check_shop]

func check_shop():
	const Proto = preload("res://src/infra/network/proto.gd")
	const Shop = preload("res://src/game/shop.gd")
	var driver = preload("res://src/infra/network/shop.gd").new()
	var panel = preload("res://src/ui/shop.gd").new()
	root.add_child(panel)
	var role := {41:5}
	var tab := {1:"Store",2:25,3:[{1:33,2:3141,12:9,13:-1}],5:75}
	driver.receive(50032,Proto.encode("shop_tab",tab),role)
	var items := {"3141":{"Name":"Test","Price":11,"BindType":2,"IsEquip":true}}
	var funds := [65,89,99,108]
	var state:Dictionary = driver.snapshot()
	var view := Shop.view(state,items,funds)
	assert(view.offers[0].price==8 and view.offers[0].maximum==8)
	const Sale = preload("res://src/ui/sale_limit.gd")
	assert(Sale.duration(86400)=="1 ngày" and Sale.duration(7200)=="2 giờ" and Sale.duration(63)=="1:03")
	var timed:Dictionary = state.duplicate(true)
	timed.tab[7] = "2099-01-01 00:00:00"
	timed.tab[3][0][13] = 1
	timed.tab[3][0][14] = 3
	var sale:Dictionary = Shop.view(timed,items,funds).offers[0]
	assert(sale.limit==3 and sale.maximum==8 and sale.duration_ms>0)
	var ordinary:Dictionary = Shop.view(timed,items,funds,false).offers[0]
	assert(ordinary.maximum==3 and Sale.caption(ordinary,0,true)=="Tuần 3")
	sale.duration_ms = 61000
	assert(Sale.caption(sale,0,false)=="Thời gian 1:00")
	assert(Sale.caption(sale,61,false)=="Thời gian 0:00")
	assert(Sale.caption(sale,61,true)=="Thời gian 0:-1")
	panel.display(view)
	panel.select(0)
	panel.change(1)
	panel.confirm()
	assert(driver.request(panel.events[0],9)==[128,"9:33:2:25:-1"])
	for kind in 4:
		state.tab[4] = kind
		var row:Dictionary = state.tab[3][0]
		for rule in [-1,0,1,2,3]:
			row[13] = rule
			row[14] = 2
			var offer:Dictionary = Shop.view(state,items,funds).offers[0]
			assert(offer.price==(8 if kind<2 else 9))
			assert(offer.maximum==([8,11,11,12][kind] if rule in [-1,3] else 2))
	var sold := Proto.encode("g2_c_player_sell_item_to_npcshop",{1:9,2:{1:81,2:3141,9:3},3:91})
	for i in 2:
		driver.receive(129,sold,role)
	var stock := Shop.stock([{1:81,2:3141,3:-1,4:1,9:1,10:1},{1:82,2:3141,3:-1,4:0,9:1,10:0}],items,false)
	preload("res://tests/npc_counter.gd").run(panel,driver,Shop,state,items,funds,stock)
	assert(role[41]==91 and driver.current_tab()[8].size()==1)
	assert(driver.request({"action":"recover","id":81},9)==[128,"9:81:3:9999:-1"])
	driver.receive(128,"0:0:81".to_utf8_buffer(),role)
	assert(driver.current_tab()[8].size()==1)
	driver.receive(128,"1:3:81".to_utf8_buffer(),role)
	assert(not driver.current_tab()[8] and role[41]==91)
	driver.clear()
	panel.free()

func check_tokens():
	preload("res://tests/token_shop.gd").run(root,preload("res://src/ui/tokens.gd"),preload("res://src/game/shop.gd"),preload("res://src/infra/network/shop.gd"),preload("res://src/infra/network/proto.gd"))
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/shop.gd").new()
	var panel = preload("res://src/ui/tokens.gd").new()
	root.add_child(panel)
	panel.launch.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9)==[50043,""])
	var offers := []
	for i in 10:
		offers.append({1:i+10,2:37,12:40+i,13:-1})
	var data := {1:[{1:"A",2:33,3:offers,4:2}],2:[{1:"B",2:44,3:offers.slice(1),4:3}],3:[{1:"test",2:"Pack",5:true,6:50}]}
	driver.receive(50043,Proto.encode("token_shop",data),{})
	var page = driver.take_catalog()
	assert(page and not driver.take_catalog())
	panel.open(preload("res://src/game/shop.gd").catalog(page,{"37":{"Name":"Food"}},[0,0,123,145]))
	assert(panel.tabs.text=="A" and panel.offers.item_count==9 and not panel.next.disabled)
	panel.next.pressed.emit()
	assert(panel.offers.item_count==1 and panel.offers.get_item_text(0).contains("49"))
	panel.change(2)
	assert(panel.tabs.text=="B" and panel.next.disabled and panel.offers.item_count==9)
	panel.change(3)
	assert(panel.offers.item_count==1 and panel.offers.get_item_text(0).contains("★ Pack"))
	panel.free()

func check_checkout():
	const Proto = preload("res://src/infra/network/proto.gd")
	const Store = preload("res://src/game/shop.gd")
	var driver = preload("res://src/infra/network/shop.gd").new()
	var panel = preload("res://src/ui/tokens.gd").new()
	root.add_child(panel)
	var data := {1:[{1:"A",2:25,3:[{1:33,2:37,12:11,13:-1}],4:2}]}
	var items := {"37":{"Name":"Food"}}
	var goods := []
	for id in range(1549,1556):
		items[str(id)] = {"Name":"Sale","ParticularType":id,"ItemValue":25}
		goods.append({1:id+10,2:id})
	driver.receive(50043,Proto.encode("token_shop",data),{})
	# The catalog is taken once; the shop keeps no copy for the host.
	var catalog:Dictionary = driver.take_catalog()
	panel.open(Store.catalog(catalog,items,[0,0,25,0],goods))
	panel.select(0)
	assert(panel.catalog.coupons.size()==5 and panel.count.max_value==2)
	panel.count.value = 3
	panel.coupon.pressed.emit()
	panel.picker.list.get_child(0).pressed.emit()
	panel.refresh()
	assert(panel.total.text.contains("16 đồng") and Store.cost(11,2,25)==16)
	panel.confirm()
	assert(driver.request(panel.events.pop_front(),9)==[128,"9:33:2:25:1560"])
	panel.select(0)
	panel.confirm()
	assert(driver.request(panel.events.pop_front(),9)==[128,"9:33:1:25:-1"])
	panel.open(Store.catalog(catalog,items,[0,0,10,0],goods))
	panel.select(0)
	panel.confirm()
	assert(panel.purchase.disabled and not panel.events)
	panel.free()

func check_packs():
	var driver = preload("res://src/infra/network/shop.gd").new()
	var panel = preload("res://src/ui/tokens.gd").new()
	var dialog = preload("res://src/ui/message_box.gd").new()
	root.add_child(panel)
	root.add_child(dialog)
	driver.receive(50043,preload("res://src/infra/network/proto.gd").encode("token_shop",
		{1:[],2:[],3:[{1:"pkg",2:"Demo",3:"",5:false,6:20}]}),{})
	panel.open(preload("res://src/game/shop.gd").catalog(driver.take_catalog(),{},[]))
	panel.change(3)
	panel.select(0)
	assert(driver.request(panel.events.pop_front(),9)==[50200,"2024:pkg"])
	assert(not driver.request({"action":"pack","id":"missing"},9))
	var prompts := []
	for packet in ["1:demo","-1","-1:demo"]:
		driver.pack_reply(packet.to_utf8_buffer(),prompts)
	assert(prompts.size()==1 and not str(prompts).contains("demo"))
	dialog.present(prompts[0])
	dialog.reply(false)
	assert(dialog.events.is_empty())
	dialog.present(prompts[0])
	dialog.reply(true)
	assert(dialog.events.pop_front()=={"op":"shop","action":"top_up"})
	panel.free()
	dialog.free()

func check_stalls():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/stalls.gd").new()
	var panel = preload("res://src/ui/stalls.gd").new()
	root.add_child(panel)
	var tips := []
	assert(not driver.request({"action":1},9,true,tips))
	assert(tips.pop_front().contains("cưỡi"))
	assert(driver.request({"action":1},9,false,tips)==[175,"9:1:-1:"])
	driver.receive(175,"-9:9:1".to_utf8_buffer(),9,false,tips)
	assert(not driver.snapshot() and tips.pop_front().contains("10"))
	var goods := [{1:55,2:37,3:-1,4:0,9:1,10:0},{1:56,2:37,3:-1,4:0,9:3,10:1}]
	var tab := {1:7,2:9,4:"Test",5:[goods[0]],6:{55:88}}
	driver.receive(176,Proto.encode("stall_data",tab),9,false,tips)
	driver.receive(175,"1:9:1".to_utf8_buffer(),9,false,tips)
	panel.display(driver.snapshot())
	panel.name_input.text = "  Shop\t  1  "
	panel.accept.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:6:-1:Shop 1"])
	assert(driver.receive(175,"1:9:6".to_utf8_buffer(),9,false,tips)==[175,"9:2:-1:"])
	driver.receive(175,"1:9:2".to_utf8_buffer(),9,false,tips)
	panel.display(preload("res://src/game/shop.gd").stall(driver.snapshot(),goods,{"37":{"Name":"Food","Price":5,"IsEquip":false,"BindType":0}}))
	assert(panel.listed[0].price==88)
	panel.inventory.select(1)
	panel.price.value = 25
	assert(panel.post.disabled)
	panel.inventory.slots[0].pressed.emit()
	panel.review(panel.events.pop_front().actions[0].intent)
	panel.set_price.pressed.emit()
	panel.price.dialog.edit.text = "11"
	panel.price.dialog.accept.pressed.emit()
	assert(panel.quote.text.contains("Thuế 1") and panel.quote.text.contains("nhận 9"))
	panel.post.pressed.emit()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:4:55:11"])
	assert(driver.request({"action":5,"id":55},9,false,tips)==[175,"9:5:55:"])
	panel.close()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:3:-1:"])
	driver.receive(175,"1:9:3".to_utf8_buffer(),9,false,tips)
	assert(not driver.mine)
	panel.free()

func check_browse():
	const Proto = preload("res://src/infra/network/proto.gd")
	const Shop = preload("res://src/game/shop.gd")
	var driver = preload("res://src/infra/network/stalls.gd").new()
	var world := WalkableLoot.new()
	assert(Shop.approach(Vector2.ZERO,Vector2(50,0),world).open)
	assert(Shop.approach(Vector2.ZERO,Vector2(100,0),world).walk==Vector2(55,0))
	assert(Shop.approach(Vector2.ZERO,Vector2(300,0),world).has("warning"))
	var tips := []
	var intent := {"action":7,"id":11}
	assert(not driver.request(intent,9,false,tips))
	assert(driver.request(intent,9,false,tips,{11:{}})==[175,"9:7:11:"])
	var tab := {1:7,2:11,4:"Shop",5:[{1:55,2:37,3:-1,4:0,9:2,10:0}],6:{55:88}}
	driver.receive(176,Proto.encode("stall_data",tab),9,false,tips)
	driver.receive(175,"1:9:7".to_utf8_buffer(),9,false,tips)
	var panel = preload("res://src/ui/stalls.gd").new()
	root.add_child(panel)
	panel.display(Shop.stall(driver.snapshot(),[],{"37":{"Name":"Food","Price":1,"IsEquip":false,"BindType":0}}))
	assert(panel.browsing and panel.sale.visible and not panel.inventory.visible)
	panel.select_listing(0)
	assert(panel.events.is_empty())
	panel.confirm()
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:8:11:55"])
	driver.receive(175,"-13:9:8".to_utf8_buffer(),9,false,tips)
	assert(tips.pop_back().contains("không đủ"))
	panel.close()
	assert(not driver.request(panel.events.pop_front(),9,false,tips))
	panel.free()

func check_trade():
	var driver = preload("res://src/infra/network/trade.gd").new()
	var peers := {93:{2:"Visitor"}}
	var prompts := []
	var tips := []
	for invalid in ["8:93:9","8:93:4:1","8:95:9:1","a:93:9:1"]:
		driver.receive(invalid,9,peers,prompts,tips)
	assert(prompts.is_empty())
	var box = preload("res://src/ui/message_box.gd").new()
	root.add_child(box)
	for ok in [false,true]:
		driver.receive("8:93:9:1",9,peers,prompts,tips)
		box.present(prompts.pop_front())
		assert(box.content.text.contains("Visitor"))
		box.reply(ok)
		assert(driver.request(box.events.pop_front(),9)==[172,"9:93:3:8" if ok else "9:93:2:8"])
		assert(driver.current_ticket()==(8 if ok else -1))
	driver.receive("-4:9:93:3",9,peers,prompts,tips)
	assert(driver.current_partner()==-1 and tips.pop_back().contains("quá xa"))
	driver.receive("8:9:93:3",9,peers,prompts,tips)
	assert(driver.current_partner()==93)
	driver.receive("8:93:9:4",9,peers,prompts,tips)
	assert(driver.current_partner()==-1 and driver.current_ticket()==-1)
	box.free()

func check_exchange():
	const Proto = preload("res://src/infra/network/proto.gd")
	const Exchange = preload("res://src/game/exchange.gd")
	preload("res://tests/exchange.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/ui/trade.gd"),preload("res://src/infra/network/trade.gd"),Exchange,Proto)
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	var driver = preload("res://src/infra/network/trade.gd").new()
	var peers := {93:{2:"Visitor"}}
	driver.request({"role":93,"ticket":7,"accepted":true},9)
	driver.receive("7:9:93:3",9,peers,[],[])
	var row := {1:55,2:37,3:-1,4:0,7:0,9:2,10:0,11:0}
	var panel = preload("res://src/ui/trade.gd").new()
	root.add_child(panel)
	game.items = {"37":{"Icon":"fruit","IconBundleDir":"bag","Name":"Food","Price":1,"IsEquip":false,"BindType":0}}
	var state := {1:6,2:93,3:9,4:{93:[row]},5:{93:119},6:{93:1}}
	driver.update(Proto.encode("exchange_data",state),9)
	assert(not driver.sheet)
	state[1] = 7
	driver.update(Proto.encode("exchange_data",state),9)
	game.capacity = 10
	game.inventory.load_role([row])
	var view = Exchange.screen(game,{"trade":driver.snapshot(9,peers),"money":10})
	assert(view.tax==11 and view.other and not view.ready)
	panel.display(view)
	assert(panel.state.theirs.slots.size()==1 and panel.finish.disabled)
	assert(not driver.request({"action":11},9))
	assert(not driver.request({"action":7,"amount":11},9,10))
	assert(driver.request({"action":7,"amount":10},9,10)==[172,"9:93:7:10"])
	var cell = panel.inventory.get_child(0)
	cell.pressed.emit()
	var add = panel.events.pop_front().actions[0].intent
	assert(driver.request(add,9)==[172,"9:93:5:55"])
	row[10] = 1
	cell.pressed.emit()
	assert(panel.events.pop_front().actions.is_empty())
	assert(driver.request({"action":9},9)==[172,"9:93:9:7"])
	assert(not driver.request({"action":9},9))
	state[6][9] = 1
	driver.update(Proto.encode("exchange_data",state),9)
	panel.display(Exchange.screen(game,{"trade":driver.snapshot(9,peers),"money":10}))
	assert(not panel.finish.disabled and panel.confirm.disabled)
	assert(driver.request({"action":11},9)==[172,"9:93:11:7"])
	assert(not driver.request({"action":11},9))
	var tips := []
	driver.receive("-11:9:93:11",9,peers,[],tips)
	assert(tips.pop_back().contains("của bạn"))
	panel.display(driver.snapshot(9,peers))
	assert(not panel.visible)
	panel.free()
	game.free()

func check_merchant():
	preload("res://tests/auto_inventory.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/game/merchant.gd"),
		preload("res://src/infra/network/session.gd"))
	const Merchant = preload("res://src/game/merchant.gd")
	var sale = Merchant.new()
	var cfg := {8:true,7:true}
	var bag := []
	for i in 99:
		bag.append({1:i,3:-1,4:0})
	bag.append({1:100,3:1,4:0})
	assert(not sale.start(0,cfg,bag,55,Vector2.ZERO))
	bag.append({1:101,3:-1,4:0})
	assert(not sale.start(9999,cfg,bag,55,Vector2.ZERO))
	assert(sale.start(10000,cfg,bag,55,Vector2(2,4)))
	var item := {"IsEquip":true,"BindType":2}
	assert(not Merchant.eligible({3:0,4:0},item) and not Merchant.eligible({3:1,4:0},item))
	assert(not Merchant.eligible({3:-1,4:1},item))
	item.BindType = 3
	assert(not Merchant.eligible({3:-1,4:0},item))
	assert(Merchant.below({"StarLevel":9},5) and not Merchant.below({"StarLevel":10},5))
	# Rows 2 and 5 rate below five stars, so the sale queues them in order.
	for row in bag:
		row[2] = 106 if row[1] in [2,5] else 107
	var rated := {"106":{"IsEquip":true,"BindType":1,"Name":"A","stars":9},"107":{"IsEquip":true,"BindType":1,"Name":"B","stars":10}}
	sale.collect(bag,rated,preload("res://tests/auto_inventory.gd").Rating.new(),5,10500)
	assert(sale.pending.map(func(order): return order.sell)==[2,5])
	assert(sale.tick(10500,cfg,bag).sell==2)
	assert(not sale.tick(11499,cfg,bag))
	assert(sale.tick(11500,cfg,bag).sell==5)
	var end:Dictionary = sale.tick(12500,cfg,bag)
	assert(end.sort and not cfg[8] and end.back.point==Vector2(2,4))
	sale.stop()
	assert(not sale.active and not sale.tick(20000,cfg,bag))
	var scene = preload("res://src/game/field.gd").new()
	root.add_child(scene)
	scene.online = true
	scene.alive = true
	scene.map_id = 55
	scene.hero = Vector2(5,9)
	scene.markers = {"npc":[[6781,1,5,9]]}
	for row in bag:
		row[2] = 106
	cfg = {7:true,8:true,9:5}
	var state := {"auto_config":{2:cfg},"goods":bag}
	assert(scene.merchant.start(0,cfg,bag,55,scene.hero))
	var back:Dictionary = scene.quest_action(state,0)
	assert(back.has("back") and not back.sort and not cfg[8])
	scene.quest_action(state,1)
	assert(not scene.merchant.active)
	scene.free()
