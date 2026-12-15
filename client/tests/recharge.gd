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
		assert(panel.list.item_count==(1 if activity==1 else 2))
		assert(panel.row_at(0).activity==activity and panel.claim.disabled==(activity!=27))
		if activity==1:
			assert(panel.claim.text=="Đã nhận" and panel.detail.text=="Food ×3")
		if activity==39:
			assert(panel.bonus_title.text.contains("1 Ức 2 Vạn 34"))
			assert(panel.list.get_item_text(0).contains("5 Vạn"))
			panel.list.select(1)
			panel.select(1)
			assert(not panel.claim.disabled and panel.detail.text=="Food ×3")
			panel.claim.pressed.emit()
			assert(driver.request(panel.events.pop_front(),9)==[638,"9:39:9"])
			driver.receive(638,"1:39:2,0".to_utf8_buffer(),0,tips)
			panel.receive(driver.snapshot(),items)
			assert(panel.bonus_page==39 and panel.list.is_selected(1))
			assert(panel.claim.disabled and panel.claim.text=="Đã nhận")
			assert(menu.hints[39].visible)
		panel.bonus_back.pressed.emit()
		assert(menu.visible and not panel.list.visible and panel.events.is_empty())
	data[1][2] = "2,2:100020034"
	data[4][2] = "0,0:80"
	driver.receive(637,Proto.encode("rechage_acitivty",data),0,tips)
	panel.receive(driver.snapshot(),items)
	assert(not panel.hints[637].visible and not menu.hints[39].visible)
	menu.buttons[27].pressed.emit()
	panel.choose(634)
	assert(not menu.visible and not panel.bonus_back.visible and panel.list.visible)
	assert(panel.list.position.y==80 and panel.list.size.y==236 and panel.claim.visible)
