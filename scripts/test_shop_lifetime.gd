extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")
const Shop = preload("res://src/game/shop.gd")

func _initialize():
	verify.call_deferred()

func check_prices(source:Dictionary):
	var panel := preload("res://src/ui/shop.gd").new()
	root.add_child(panel)
	var state := source.duplicate(true)
	var row:Dictionary = state.tab[3][0]
	var funds := [300000000,300000000,300000000,300000000]
	var catalog := {"3141":{"Name":"Test","Price":100020004}}
	state.tab[5] = 75
	row[12] = 50002
	for kind in 4:
		state.tab[4] = kind
		panel.display(Shop.view(state,catalog,funds))
		panel.select(0)
		panel.change(1)
		panel.inspect.pressed.emit()
		assert(panel.events.pop_back().row.get(12)==100)
		var amount := "7501 Vạn 5003" if kind<2 else "5 Vạn 2"
		var total := "150030006" if kind<2 else "100004"
		assert(panel.rows.get_item_text(0).contains(amount))
		assert(panel.detail.text.contains(amount) and panel.detail.text.contains("gốc 1 Ức 2 Vạn 4"))
		assert(panel.detail.text.contains("Tổng giá "+total))
	state.tab[5] = 0
	panel.display(Shop.view(state,catalog,funds))
	panel.select(0)
	assert(panel.detail.text.contains("5 Vạn 2") and not panel.detail.text.contains("gốc"))
	row[10] = 20000
	panel.display(Shop.view(state,catalog,funds))
	panel.select(0)
	panel.change(1)
	assert(panel.detail.text.contains("20000 Bang cống") and panel.detail.text.contains("40000 Bang cống"))
	panel.free()
	print("PASS NPC unit, discount, original price and numeric totals for all four currencies")

func check_offer_title(source:Dictionary):
	var state := source.duplicate(true)
	var goods := {"3141":{"Name":"Base","Price":11},"3142":{"Name":"Changed","Price":13}}
	var funds := [500,500,500,500]
	var panel = preload("res://src/ui/shop.gd").new()
	root.add_child(panel)
	var card := {"id":3141,"name":"Base - Suffix - Chưa cường hóa","color":Color("14a9ff"),
		"source":{2:3141},"count":1,"icon":[]}
	panel.set_inventory({"slots":{},"capacity":36,"buyback":[],"cards":{33:card}},{})
	panel.display(Shop.view(state,goods,funds))
	panel.select(0)
	assert(panel.rows.get_item_tooltip(0)==card.name)
	assert(panel.product.visible and panel.product.text==card.name)
	assert(panel.product.get_theme_color("font_color")==card.color)
	assert(panel.preview.visible and panel.preview.entry.id==3141)
	panel.switch_to(1)
	assert(not panel.product.visible)
	panel.switch_to(0)
	panel.select(0)
	assert(panel.product.text==card.name)
	panel.dismiss()
	assert(not panel.product.visible)
	# Reuse the listing number with another item before the old preview is replaced.
	state.tab[3][0][2] = 3142
	panel.display(Shop.view(state,goods,funds))
	panel.select(0)
	assert(panel.product.text=="Changed" and not panel.preview.visible)
	assert(panel.product.get_theme_color("font_color")==Color.WHITE)
	panel.free()
	print("PASS NPC equipment names and colors, tab changes and reused listing number")

func verify():
	var panel = preload("res://src/ui/shop.gd").new()
	var shop = preload("res://src/infra/network/driver/shop.gd").new()
	root.add_child(panel)
	var tab := {1:"Store",2:25,3:[{1:33,2:3141,12:9,13:-1}],5:75}
	shop.receive(50032,Proto.encode("shop_tab",tab),{})
	var state:Dictionary = shop.snapshot()
	check_prices(state)
	check_offer_title(state)
	var row:Dictionary = state.tab[3][0]
	var funds := [100,100,100,100]
	for kind in 4:
		state.tab[4] = kind
		for discount in [0,75]:
			state.tab[5] = discount
			var offer := Shop.offer(state.tab,row,{"Price":11},funds)
			assert(offer.discount==(discount>0) and offer.original==11)
			assert(offer.price==(9 if kind>=2 else (8 if discount else 11)))
			var unknown := Shop.offer(state.tab,row,{},funds)
			assert(unknown.original==0 and unknown.price==(9 if kind>=2 else 0))
	panel.display(Shop.view(state,{"3141":{"Name":"Test","Price":11}},funds))
	panel.select(0)
	tab[2] = 47
	shop.receive(50032,Proto.encode("shop_tab",tab),{})
	assert(shop.snapshot().is_empty() and panel.selected==0)
	assert(shop.request({"action":"buy","id":33,"count":2},9)==[128,"9:33:2:25:-1"])
	panel.hide()
	assert(shop.request(panel.events.pop_back(),9)==[])
	assert(shop.request({"action":"buy","id":33,"count":2},9).is_empty())
	shop.receive(50032,Proto.encode("shop_tab",tab),{})
	assert(shop.snapshot().tab[2]==47)
	panel.free()

	var tokens = preload("res://src/ui/tokens.gd").new()
	root.add_child(tokens)
	var source := {1:[tab],2:[],3:[]}
	shop.receive(50043,Proto.encode("token_shop",source),{})
	tokens.open(Shop.catalog(shop.take_catalog(),{"3141":{"Name":"Test","Price":11}},funds))
	tab[2] = 11
	shop.receive(50043,Proto.encode("token_shop",source),{})
	# The held catalog keeps the first store until it is closed.
	assert(not shop.take_catalog())
	assert(shop.request({"action":"purchase","id":33,"count":1,"group":1,"store":47,"coupon":-1},9)==[128,"9:33:1:47:-1"])
	assert(shop.request({"action":"purchase","id":33,"count":1,"group":1,"store":11,"coupon":-1},9).is_empty())
	tokens.change(0)
	assert(shop.request(tokens.events.pop_front(),9)==[])
	shop.receive(50043,Proto.encode("token_shop",source),{})
	assert(shop.take_catalog()[1][0][2]==11)
	tokens.free()

	var tip = preload("res://src/ui/item_details.gd").new()
	root.add_child(tip)
	var info := {"name":"Test","icon":"","color":Color.YELLOW,"quality":"blue","units":7,
		"author":"","price":"","lines":[["Item","abcdef"]]}
	var card := {"main":info,"other":{},"actions":[{"label":"Buy","intent":{"op":"pick"}}]}
	tip.display(card,{},{})
	var old:Button = tip.actions.get_child(0)
	tip.close.pressed.emit()
	assert(not tip.visible and not tip.actions.get_child_count() and not tip.cards[0].body.get_parsed_text())
	tip.display(card,{},{})
	old.pressed.emit()
	assert(tip.visible and not tip.events)
	tip.actions.get_child(0).pressed.emit()
	assert(not tip.visible and tip.events==[{"op":"pick"}])
	tip.free()

	var signs = preload("res://src/ui/stall_labels.gd").new()
	var driver = preload("res://src/infra/network/driver/stalls.gd").new()
	var game = preload("res://src/game/field.gd").new()
	root.add_child(signs)
	assert(signs.pool.size()==5 and signs.pool.capacity==500)
	assert(signs.get_children().all(func(node): return not node.visible))
	root.add_child(game)
	game.alive = true
	game.online = true
	game.hero = Vector2(10,20)
	game.update_player({"peer":13,"spawn":Vector2(10,20),"direction":2,"name":"A","sex":0,"speed":10,"hp":100})
	var peers := {13:{}}
	for msg in ["9:Tea","13:Trà","13:Bad:Msg","15:Bad"]:
		driver.announce(msg.to_utf8_buffer(),9,peers)
	assert(driver.title=="Tea" and peers=={13:{33:"Trà"}})
	game.stalls(peers,driver.title)
	assert(game.players[13].posture.seated and game.is_seated())
	var sheet:Texture2D
	var path := OS.get_environment("TOP_ART")
	if path:
		sheet = ImageTexture.create_from_image(Image.load_from_file(path+"/top_functions.png"))
	var rows := [{"id":13,"leader":false,"point":Vector2(350,330),"mounted":false},
		{"id":9,"leader":true,"point":Vector2(540,330),"mounted":false}]
	for now in [0,99,100,999,1000]:
		signs.update_rows(rows,game.vendors,driver.title,1.0,5,now,sheet)
		assert(signs.active[13].sign.visible==(now>=100))
		assert(signs.active[9].sign.visible==(now>=1000))
	var button:Button = signs.active[13].sign
	if sheet:
		assert(button.get_theme_stylebox("normal").texture==sheet)
		assert(signs.plate.region_rect==Rect2(776,58,317,45))
	assert(button.text=="Trà" and is_equal_approx(button.get_global_rect().end.y,270))
	signs.active[9].sign.pressed.emit()
	assert(signs.take()==0)
	rows[0].point += Vector2(15,0)
	signs.update_rows(rows,game.vendors,driver.title,1.25,5,1100,sheet)
	assert(is_equal_approx(button.get_global_rect().get_center().x,365))
	assert(is_equal_approx(button.get_global_rect().end.y,255))
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)
	assert(signs.take()==13 and signs.take()==0)
	button.pressed.emit()
	assert(game.visit_vendor(13).has("warning"))
	driver.announce("9:".to_utf8_buffer(),9,peers)
	game.stalls(peers,driver.title)
	game.posture.flying = true
	assert(game.visit_vendor(13).is_empty())
	game.posture.cancel()
	game.casting.waiting = true
	assert(game.visit_vendor(13).is_empty())
	game.casting.waiting = false
	assert(game.visit_vendor(13)=={"seller":13})
	assert(driver.request({"action":7,"id":13},9,false,[],peers)==[175,"9:7:13:"])
	for msg in ["9:","13:"]:
		driver.announce(msg.to_utf8_buffer(),9,peers)
	game.stalls(peers,driver.title)
	assert(not game.players[13].posture.seated and not game.is_seated())
	signs.update_rows(rows,game.vendors,driver.title,1,5,1101)
	assert(not signs.active and not signs.take() and not button.text)
	signs.update_rows(rows,{13:"Other"},"",1,6,1200)
	assert(not signs.active[13].sign.visible and signs.get_child_count()==5)
	signs.update_rows([],{},"",1,6,1300)
	assert(not signs.active and signs.pool.size()==5)
	var fresh := []
	var titles := {}
	for id in range(1,7):
		fresh.append({"id":id,"leader":false,"mounted":false,"point":Vector2.ZERO})
		titles[id] = str(id)
	signs.update_rows(fresh,titles,"",1,7,1400)
	assert(signs.get_child_count()==6 and not signs.pool.size())
	signs.update_rows([],{},"",1,7,1500)
	assert(signs.pool.size()==6 and signs.get_children().all(func(node): return not node.visible and not node.text))
	game.free()
	signs.free()
	print("PASS shop lifetime, pricing, stale tooltip actions, seller signs, posture and click")
	quit()
