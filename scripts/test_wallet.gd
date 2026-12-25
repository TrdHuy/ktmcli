extends SceneTree

const Wallet = preload("res://src/game/wallet.gd")

func _initialize():
	start.call_deferred()

func start():
	verify()
	quit()

func verify():
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	var bag = ui.bag
	var submission = ui.submission
	var shop = ui.shop
	var art := {}
	var icons := []
	for name in ["Icon_BacKhoa","Icon_Bac","Icon_Gold","Icon_GoldKhoa"]:
		var image := ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
		icons.append(image)
		art["token_"+name] = image
	ui.open(art)
	ui.layout(Vector2(1280,720))
	for amount in [0,10000,100020003]:
		var labels := Wallet.labels([5,amount,7,8])
		ui.wallet(labels)
		ui.crystals.rebuild(50138 if amount==0 else 0,{})
		for window in [ui.signet,ui.level_up,ui.enhance,ui.crystals,ui.trade,ui.warehouse,ui.stalls,ui.tokens]:
			var grid = window.purse
			for slot in grid.get_child_count():
				var type_id = grid.currencies[slot]
				assert(grid.get_child(slot).text==labels[type_id] and grid.get_child(slot).picture.texture==icons[type_id])
		for i in 4:
			shop.display({"name":"Test","open":true,"offers":[],"currency":i})
			for box in [bag.balances[i],submission.funds[i],shop.balance]:
				assert(box.text==labels[i] and box.picture.texture==icons[i] and box.picture.visible)
		shop.switch_to(1)
		assert(not shop.balance.visible)
	assert(bag.balances[1].text=="Bạc  1 Ức 2 Vạn 3")
	shop.display({"name":"Test","open":true,"offers":[],"currency":5})
	assert(shop.balance.text=="" and not shop.balance.picture.visible)
	bag.wallet(Wallet.labels([1,2,3,4]),{})
	assert(not bag.balances[3].picture.visible and bag.balances[3].text=="Đồng khóa  4")
	ui.free()
	print("PASS wallet icons, live values, changed shop currency and missing artwork")
