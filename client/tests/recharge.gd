extends RefCounted

static func check(panel,driver,Proto):
	var tips := []
	var menu = panel.recharge
	panel.choose(637)
	assert(driver.request(panel.events.pop_front(),9)==[637,"9"])
	var rewards := [{1:13,2:50000,3:"37,2"},{1:9,2:100000000,3:"37,3"}]
	var data := {1:{1:rewards,2:"0,1:100020034"},2:{1:rewards,2:"2,0:10000"},
		3:{1:[{1:37,2:3}],4:"2:0"},4:{1:rewards,2:"1,0:80"}}
	var items := {"37":{"Name":"Food"}}
	driver.receive(637,Proto.encode("rechage_acitivty",data),0,tips)
	panel.receive(driver.snapshot(),items)
	assert(menu.visible and not panel.list.visible and not panel.claim.visible)
	assert(panel.hints[637].visible and menu.buttons.keys()==[1,27,38,39])
	assert(menu.totals[38].text=="1 Vạn" and menu.totals[39].text=="1 Ức 2 Vạn 34")
	assert(menu.money(0)=="0" and menu.money(9999)=="9999" and menu.money(100000000)=="1 Ức")
	for activity in menu.buttons:
		assert(menu.hints[activity].visible==(activity in [27,39]))
		menu.buttons[activity].pressed.emit()
		assert(panel.bonus_page==activity and not menu.visible and panel.bonus_back.visible)
		var cards:Array = panel.bonus_pages[activity].cards
		assert(cards.size()==(1 if activity==1 else 2))
		assert(not panel.list.visible and not panel.claim.visible)
		assert(cards[0].activity==activity and cards[0].claim.disabled==(activity!=27))
		if activity==1:
			assert(cards[0].claim.text=="Đã nhận" and cards[0].goods[0].label=="Food ×3")
		if activity==39:
			assert(panel.bonus_title.text.contains("1 Ức 2 Vạn 34"))
			assert(cards[0].amount.text=="5 Vạn")
			assert(not cards[1].claim.disabled and cards[1].goods[0].label=="Food ×3")
			cards[1].claim.pressed.emit()
			assert(driver.request(panel.events.pop_front(),9)==[638,"9:39:9"])
			driver.receive(638,"1:39:2,0".to_utf8_buffer(),0,tips)
			panel.receive(driver.snapshot(),items)
			assert(panel.bonus_page==39 and panel.bonus_pages[39].cards[1].claim==cards[1].claim)
			assert(cards[1].claim.disabled and cards[1].claim.text=="Đã nhận")
			assert(menu.hints[39].visible)
		panel.bonus_back.pressed.emit()
		assert(menu.visible and not panel.list.visible and panel.events.is_empty())
	data[1][2] = "2,2:100020034"
	data[4][2] = "0,0:80"
	driver.receive(637,Proto.encode("rechage_acitivty",data),0,tips)
	panel.receive(driver.snapshot(),items)
	assert(not panel.hints[637].visible and not menu.hints[39].visible)
	menu.buttons[27].pressed.emit()
	# A state-only update can enable a button but does not create a callback.
	driver.receive(638,"1:27:1,0".to_utf8_buffer(),0,tips)
	panel.receive(driver.snapshot(),items)
	var enabled = panel.bonus_pages[27].cards[1].claim
	assert(not enabled.disabled)
	enabled.pressed.emit()
	assert(panel.events.is_empty())
	check_art(panel,driver,Proto,data,items)
	panel.choose(634)
	assert(not menu.visible and not panel.bonus_back.visible and panel.list.visible)
	assert(panel.list.position.y==80 and panel.list.size.y==236 and panel.claim.visible)

static func check_art(panel,driver,Proto,data:Dictionary,items:Dictionary):
	var atlas := {"recharge":ImageTexture.create_from_image(Image.create(1024,1000,false,Image.FORMAT_RGBA8))}
	var menu = panel.recharge
	panel.show()
	panel.panel.show()
	panel.bonus_back.pressed.emit()
	data[4][2] = "1,0:80"
	data[4][1][0][3] = "37,1|invalid|9999,1|37,2|37,3|37,4|37,5|37,6"
	items["37"].merge({"IconBundleDir":"Food","Icon":"Test"})
	atlas["items0"] = ImageTexture.create_from_image(Image.create(48,48,false,Image.FORMAT_RGBA8))
	var icons := {"Food/Test":[0,0,0,48,48]}
	var packet = Proto.encode("rechage_acitivty",data)
	driver.receive(637,packet,0,[])
	panel.receive(driver.snapshot(),items,icons,atlas)
	var hint = menu.hints[27]
	hint._process(0.4)
	assert(is_equal_approx(hint.self_modulate.a,0.4))
	driver.receive(638,"1:27:2,0".to_utf8_buffer(),0,[])
	panel.receive(driver.snapshot(),items,icons,atlas)
	assert(hint.visible and is_equal_approx(hint.self_modulate.a,0.4))
	driver.receive(637,packet,0,[])
	driver.receive(638,"1:27:2,0".to_utf8_buffer(),0,[])
	panel.receive(driver.snapshot(),items,icons,atlas)
	assert(hint.visible and hint.self_modulate.a==0)
	for activity in menu.buttons:
		var button = menu.buttons[activity]
		assert(button.flat and button.face.texture.region.position.x==menu.buttons.keys().find(activity)*256)
		button.pressed.emit()
		assert(panel.bonus_back.flat and not menu.visible)
		var page = panel.bonus_pages[activity]
		assert(page.visible and page.column.get_child_count()==2)
		assert(page.column.get_child(0) is TextureRect if activity==1 else page.cards.size()==2)
		assert(panel.bonus_back.action.texture.region.position.y==(724 if activity==1 else 664))
		assert(not page.get_rect().intersects(panel.bonus_back.get_rect()))
		assert(page.cards[0].art.visible and page.cards[0].claim.flat)
		if activity==1:
			assert(page.cards[0].stamp.visible and page.cards[0].stamp.texture.region==Rect2(900,664,120,98))
		if activity==27:
			var card = page.cards[0]
			assert(card.goods.size()==6 and not card.goods[0].unbound)
			var box = card.strip.get_child(0).get_child(5)
			assert(box.icon is AtlasTexture and box.entry.count==6)
			assert(card.claim.disabled and card.stamp.visible)
		if activity==39:
			assert(panel.bonus_back.total.text=="1 Ức 2 Vạn 34")
		panel.bonus_back.pressed.emit()
		assert(menu.visible and not page.visible)
	hint.auto_play = false
	hint.hide()
	hint.show()
	assert(not hint.is_processing())
	hint.duration = 4
	hint.play()
	hint._process(1)
	assert(hint.self_modulate.a==0.5)
	hint.stop()
	hint._process(1)
	assert(hint.self_modulate.a==0.5)
	hint.duration = 0
	hint.play()
	hint._process(0)
	assert(hint.self_modulate.a==1)
	hint._process(0)
	hint._process(0)
	assert(hint.self_modulate.a==0)
	hint.auto_play = true
	hint.duration = 2
