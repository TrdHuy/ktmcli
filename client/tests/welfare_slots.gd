extends RefCounted

static func check(panel,driver,model):
	panel.show()
	panel.panel.show()
	var slots = panel.slots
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
		driver.receive(kind,model.encode("level_up_gift_config" if kind==634 else "total_day_login_series",page),3,[])
		panel.receive(driver.snapshot(),definitions,icons,atlas)
		assert(slots.rewards.item_count==2 and slots.rewards.get_item_icon(0) is AtlasTexture)
		assert(slots.rewards.get_item_custom_fg_color(1)==slots.COLORS[1])
		panel.claim.pressed.emit()
		assert(driver.request(panel.events.pop_front(),9)==[kind+1,"9:1"])
		panel.list.select(1)
		panel.select(1)
		assert(slots.rewards.get_item_custom_fg_color(0)==slots.COLORS[0])
		panel.list.select(0)
		panel.select(0)
		panel.claim.pressed.emit()
		assert(panel.events.is_empty())
		driver.receive(kind+1,("1:1" if kind==634 else "9:1:1").to_utf8_buffer(),3,[])
		panel.receive(driver.snapshot(),definitions)
		assert(panel.claim.disabled and slots.rewards.get_item_custom_fg_color(1)==slots.COLORS[2])
	for kind in [541,543]:
		panel.choose(kind)
		assert(driver.request(panel.events.pop_front(),9)==[kind,"9"])
		var online:bool = kind==541
		var goods := [{1:37,2:1},{1:37,2:2}]
		var schema := "every_day_on_line_event" if online else "seven_days_login"
		var page := {2:true,3:[{1:1,2:300,3:goods}],4:299} if online else {1:[{1:goods,2:7,3:1}],3:true,4:1}
		driver.receive(kind,model.encode(schema,page),3,[],100)
		panel.receive(driver.snapshot(100),definitions)
		assert(panel.claim.disabled and slots.progress.visible==online)
		if online:
			assert(panel.list.get_item_text(0).contains("5 phút") and slots.progress.value==99)
			panel.advance(1099)
			assert(slots.progress.value==99)
			panel.advance(1100)
			assert(slots.progress.value==100 and panel.claim.disabled)
			panel.advance(2100)
			assert(slots.online.text.contains("5 phút 1 giây"))
		assert(slots.rewards.get_item_custom_fg_color(0)==slots.COLORS[1])
		assert(not driver.request({"kind":kind,"action":"claim"},9))
		page[4] = 301 if online else 2
		driver.receive(kind,model.encode(schema,page),3,[],3000)
		panel.receive(driver.snapshot(3000),definitions)
		assert(not panel.claim.disabled and slots.heading.text.contains("ngẫu nhiên"))
		assert(slots.preview.visible and slots.preview.text=="Food ×1")
		slots.preview.pressed.emit()
		assert(slots.rewards.visible and slots.rewards.item_count==2 and slots.back.visible)
		slots.back.pressed.emit()
		assert(not slots.rewards.visible and slots.preview.visible)
		panel.claim.pressed.emit()
		assert(panel.claim.disabled and driver.request(panel.events.pop_front(),9)==[kind+1,"9"])
		driver.receive(kind+1,"9:1:1:302:37,2".to_utf8_buffer(),3,[],3100)
		panel.receive(driver.snapshot(3100),definitions)
		assert(slots.reel.visible and slots.stop==11 and panel.rolling)
		for i in 420:
			slots._process(1.0/60.0)
		assert(slots.passed==11 and slots.tiles[0].text=="Food ×2")
		assert(not driver.snapshot(10099))
		panel.receive(driver.snapshot(10100),definitions)
		assert(not slots.reel.visible and panel.claim.disabled and slots.rewards.item_count==1)
		assert(slots.rewards.get_item_text(0)=="Food ×2" and slots.rewards.get_item_custom_fg_color(0)==slots.COLORS[2])
		slots.display(slots.prizes,1,true,"37,3")
		assert(not slots.reel.visible)
		page[5] = 1
		page[6] = "|broken"
		driver.receive(kind,model.encode(schema,page),3,[],11000)
		panel.receive(driver.snapshot(11000),definitions)
		assert(slots.rewards.item_count==2)
		page[6] = "|37,1"
		driver.receive(kind,model.encode(schema,page),3,[],12000)
		panel.receive(driver.snapshot(12000),definitions)
		assert(slots.rewards.item_count==1 and slots.rewards.get_item_text(0)=="Food ×1")
	panel.choose(0)
	assert(not slots.visible and not slots.is_processing() and not panel.is_processing())
	print("PASS welfare item states, elapsed progress, server gating, reels, history and reset")
