extends RefCounted

static func check(panel,driver,model):
	panel.dismiss()
	panel.events.clear()
	panel.show()
	panel.panel.show()
	var slots = panel.daily_pages[541]
	assert(slots.duration(0)=="0 giây" and slots.duration(3601)=="1 giờ 1 giây")
	assert(slots.duration(3720)=="1 giờ 2 phút")
	assert(slots.percent(299,300)==99 and slots.percent(301,300)==100)
	var definitions := {"37":{"Name":"Food","IconBundleDir":"kit","Icon":"dish"}}
	var icons := {"kit/dish":[0,0,0,16,16]}
	var atlas := {"items0":ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))}
	for kind in [634,553]:
		panel.choose(kind)
		assert(driver.request(panel.events.pop_front(),9)==[kind,"9"])
		var page := {1:[{1:1,2:3,3:"37,1|37,2|39,1"},{1:2,2:4,3:"37,2"}],4:3}
		if kind==634:
			page.erase(4)
		else:
			page[3] = true
		driver.receive(kind,model.encode("level_up_gift_config" if kind==634 else "total_day_login_series",page),3,[])
		panel.receive(driver.snapshot(),definitions,icons,atlas)
		var card = panel.milestones.cards[0]
		assert(card.goods.size()==2 and card.boxes.get_child(0).icon is AtlasTexture)
		assert(card.state==1 and card.claim.visible and not card.claim.disabled)
		card.claim.pressed.emit()
		assert(driver.request(panel.events.pop_front(),9)==[kind+1,"9:1"])
		assert(panel.milestones.cards[1].state==0 and not panel.milestones.cards[1].claim.visible)
		card.claim.pressed.emit()
		assert(panel.events.is_empty())
		if kind==553:                                              # túi thiếu ô trống: quà còn nguyên, bấm lại được
			driver.receive(554,"9:1:-3".to_utf8_buffer(),3,[])
			panel.receive(driver.snapshot(),definitions)
			assert(card.state==1 and not card.claim.disabled and not driver.snapshot())
			card.claim.pressed.emit()
			assert(card.claim.disabled and driver.request(panel.events.pop_front(),9)==[554,"9:1"])
		driver.receive(kind+1,("1:1" if kind==634 else "9:1:1").to_utf8_buffer(),3,[])
		panel.receive(driver.snapshot(),definitions)
		assert(card.claim.disabled and card.state==2 and card.status.text=="Đã nhận")
	for kind in [541,543]:
		panel.choose(kind)
		slots = panel.slots
		assert(driver.request(panel.events.pop_front(),9)==[kind,"9"])
		var online:bool = kind==541
		var goods := [{1:37,2:1},{1:37,2:2}]
		var schema := "every_day_on_line_event" if online else "seven_days_login"
		var page := {2:true,3:[{1:1,2:300,3:goods}],4:299} if online else {1:[{1:goods,2:7,3:1}],3:true,4:1}
		driver.receive(kind,model.encode(schema,page),3,[],100)
		panel.receive(driver.snapshot(100),definitions)
		var cell = slots.cells[0]
		assert(panel.claim.disabled and cell.progress.visible==online)
		if online:
			assert(cell.title.text.contains("5 phút") and cell.progress.value==99)
			panel.advance(1099)
			assert(cell.progress.value==99)
			panel.advance(1100)
			assert(cell.progress.value==100 and panel.claim.disabled)
			panel.advance(2100)
			assert(slots.footer.text.contains("5 phút 1 giây"))
		assert(cell.state==1)
		assert(not driver.request({"kind":kind,"action":"claim"},9))
		page[4] = 301 if online else 2
		driver.receive(kind,model.encode(schema,page),3,[],3000)
		panel.receive(driver.snapshot(3000),definitions)
		cell = slots.cells[0]
		assert(not panel.claim.disabled)
		assert(cell.preview.visible and cell.prizes[0].label=="Food ×1")
		cell.preview.pressed.emit()
		assert(slots.popup.visible and slots.popup.rewards.get_child_count()==2)
		assert(slots.popup.heading.get_parsed_text().contains("ngẫu nhiên"))
		slots.popup.back.pressed.emit()
		assert(not slots.popup.visible)
		panel.claim.pressed.emit()
		assert(panel.claim.disabled and driver.request(panel.events.pop_front(),9)==[kind+1,"9"])
		# Túi thiếu ô trống: máy chủ trả -1, nút Nhận phải sáng lại để bấm tiếp trong cùng lần mở bảng (KiemTheMobile#352).
		driver.receive(kind+1,("9:-1:0:302:" if online else "9:-1:0:2:37,1").to_utf8_buffer(),3,[],3050)
		panel.receive(driver.snapshot(3050),definitions)
		assert(not panel.claim.disabled and not panel.rolling and slots.cells[0]==cell and not driver.snapshot(3060))
		panel.claim.pressed.emit()
		assert(panel.claim.disabled and driver.request(panel.events.pop_front(),9)==[kind+1,"9"] and panel.events.is_empty())
		driver.receive(kind+1,"9:1:1:302:37,2".to_utf8_buffer(),3,[],3100)
		panel.receive(driver.snapshot(3100),definitions)
		assert(cell.reel.stop==11 and panel.rolling)
		for i in 420:
			cell._process(1.0/60.0)
		assert(cell.reel.passed==11 and cell.tiles[1].visible and cell.tiles[1].entry.count==2)
		assert(not driver.snapshot(10099))
		panel.receive(driver.snapshot(10100),definitions)
		assert(cell.state==2 and panel.claim.disabled and cell.taken.visible)
		# A timed state update keeps the original list until the next full query.
		cell.preview.pressed.emit()
		assert(slots.popup.rewards.get_child_count()==2 and slots.popup.rewards.get_child(0).entry.source[10]==1)
		slots.popup.back.pressed.emit()
		page[5] = 1
		page[6] = "|broken"
		driver.receive(kind,model.encode(schema,page),3,[],11000)
		panel.receive(driver.snapshot(11000),definitions)
		assert(slots.cells[0].prizes.size()==2)
		page[6] = "|37,1"
		driver.receive(kind,model.encode(schema,page),3,[],12000)
		panel.receive(driver.snapshot(12000),definitions)
		assert(slots.cells[0].prizes.size()==1 and slots.cells[0].prizes[0].label=="Food ×1")
		check_extended(panel,kind,definitions)
	panel.choose(0)
	assert(not slots.visible and not slots.is_processing() and not panel.is_processing())
	print("PASS welfare item states, elapsed progress, server gating, reels, history and reset")

# Đang mở thẻ Online ngày mà đủ giờ (KiemTheMobile#358): nút sáng đúng lúc server cho nhận, kể cả sau khi bị từ chối hoặc vừa nhận xong mốc trước.
static func ripen(panel,driver,model):
	var definitions := {"37":{"Name":"Food"}}
	var goods := [{1:37,2:1},{1:37,2:2}]
	panel.events.clear()
	panel.show()
	panel.panel.show()
	panel.choose(541)
	assert(driver.request(panel.events.pop_front(),9)==[541,"9"])
	driver.receive(541,model.encode("every_day_on_line_event",{2:true,3:[{1:1,2:300,3:goods},{1:2,2:310,3:goods},{1:3,2:320,3:goods}],4:298}),3,[],0)
	var tick := func(now:int) -> bool:
		var view:Dictionary = driver.snapshot(now)
		if view:
			panel.receive(view,definitions)
		panel.advance(now)
		return not panel.claims[541].disabled
	var claim := func():
		panel.claims[541].pressed.emit()
		assert(panel.claims[541].disabled and driver.request(panel.events.pop_front(),9)==[542,"9"] and panel.events.is_empty())
	assert(not tick.call(0) and not tick.call(2999) and not driver.request({"action":"claim","kind":541},9))
	assert(not panel.hints[541].visible)
	var cells:Array = panel.daily_pages[541].cells.duplicate()
	assert(tick.call(3000) and panel.hints[541].visible)
	assert(panel.daily_pages[541].cells==cells and panel.daily_pages[541].footer.text.contains("Nhấn"))
	# Chờ trả lời thì nút khóa, kể cả khi mốc sau cũng vừa đủ giờ.
	claim.call()
	assert(not tick.call(3500) and not tick.call(13500))
	driver.receive(542,"9:-1:0:311:".to_utf8_buffer(),3,[],13500)
	assert(tick.call(13500))
	claim.call()
	driver.receive(542,"9:1:1:312:37,2".to_utf8_buffer(),3,[],14000)
	for now in [14000,17000,20999]:
		assert(not tick.call(now) and panel.views[541].rolling)
	# Quay xong: mốc 2 đủ giờ từ trước nên sáng ngay, đồng hồ không lùi 7 giây.
	assert(tick.call(21000) and panel.seconds==319 and panel.daily_pages[541].cells[0].state==2)
	claim.call()
	driver.receive(542,"9:1:2:319:37,1".to_utf8_buffer(),3,[],21000)
	assert(not tick.call(21000) and not tick.call(27999))
	# Quay xong ở giây 326, mốc 3 đủ giờ trong lúc quay: khung sau thì nút sáng.
	tick.call(28000)
	assert(tick.call(28001) and panel.seconds==326)
	claim.call()
	driver.receive(542,"9:1:3:326:37,1".to_utf8_buffer(),3,[],28000)
	assert(not tick.call(28000) and not tick.call(35000) and not tick.call(99000) and not panel.hints[541].visible)
	panel.dismiss()
	panel.events.clear()

static func check_extended(panel,kind:int,items:Dictionary):
	var view := {"kind":kind,"rows":[],"step":0,"record":301,"open":false,"received_ms":100}
	panel.receive(view,items)
	var slots = panel.slots
	assert(slots.cells.is_empty() and panel.claim.disabled and slots.footer.text.contains("chưa được mở"))
	view.open = true
	for i in 7:
		view.rows.append({"id":i+1,"state":int(i==0),"threshold":300*(i+1) if kind==541 else i+1,
			"goods":"37,1|37,2|bad|37,3|37,4|37,5|37,6|37,7"})
	var art := {"daily":ImageTexture.create_from_image(Image.create(1024,492,false,Image.FORMAT_RGBA8)),
		"milestones":ImageTexture.create_from_image(Image.create(1024,1520,false,Image.FORMAT_RGBA8))}
	panel.receive(view,items,{},art)
	assert(slots.cells.size()==7 and slots.banner.texture.region.position.y==(0 if kind==541 else 200))
	assert(slots.cells[0].state==1 and slots.cells[1].state==0)
	var first = slots.cells[0]
	first.play("37,8")
	assert(first.reel.stop==-1)
	view.merge({"rolling":true,"roll_id":1,"prize":"37,7"})
	panel.receive(view,items,{},art)
	assert(first.reel.stop==41 and slots.cells[1].reel.stop==-1)
	for i in 420:
		first._process(1.0/60.0)
	assert(first.reel.passed<first.reel.stop)
	view.rolling = false
	view.step = 1
	view.rows[0].state = 2
	view.rows[0].goods = "37,7"
	panel.receive(view,items,{},art)
	assert(first.taken.visible and first.prizes.size()==7 and first.is_processing())
	assert(first.effect.texture.region.position.y==1280)
	for i in 650:
		first._process(1.0/60.0)
	assert(first.reel.passed==first.reel.stop and first.tiles[6].visible and first.tiles[6].entry.count==7)
	first.preview.pressed.emit()
	assert(slots.popup.rewards.get_child_count()==7 and slots.popup.visible)
	slots.popup.back.pressed.emit()
	panel.receive(view,items,{},art)
	assert(slots.cells[0].prizes.size()==1 and slots.cells[0].prizes[0].count==7)
