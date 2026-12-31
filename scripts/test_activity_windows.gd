extends "test_map_actions.gd"

const Frames = preload("res://tests/social_wire.gd")

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.link.driver
	driver.character = Codec.initial("role_data")
	driver.character[1] = 7
	driver.character[5] = 20
	driver.quiet_profile.level = 20                            # điểm tiềm năng đã hỏi lúc vào game
	await check_gift(scene,driver)
	await check_agenda(scene)
	await check_shells(scene,driver)
	await check_welfare(scene,driver)
	await check_boards(scene,driver)
	scene.free()
	print("PASS activity windows")
	quit()

# Server mở ô mã quà, như gói 50063 báo UIGiftCode.
func open_gift(scene):
	var desk = scene.game.desk
	desk.surface = scene.surface()
	desk.session.windows = [{"name":"UIGiftCode","open":true}]
	desk.session.goods = []
	scene.game.world.forge.receive_inputs()
	desk.session.windows = []
	scene.settle()

func receive_boards(scene):
	scene.take_frame()
	scene.game.desk.surface = scene.surface()
	scene.game.world.events.receive()
	scene.settle()

func check_gift(scene,driver):
	var box = scene.view.submission
	open_gift(scene)
	box.confirm()
	await scene.act(box.events.pop_front())
	assert(box.visible and driver.sent.is_empty())
	box.code.text = "TEST-123"
	var revision:int = box.revision
	open_gift(scene)
	assert(box.code.text=="TEST-123" and box.revision==revision)
	box.confirm()
	var intent:Dictionary = box.events.pop_front()
	await scene.act(intent)
	await scene.act(intent)
	assert(not box.visible and driver.sent==[[252,"7:TEST-123".to_utf8_buffer()]])
	driver.sent.clear()
	open_gift(scene)
	assert(box.code.text.is_empty() and revision!=box.revision)
	box.hide()

func check_agenda(scene):
	var agenda = scene.view.agenda
	var action := {"op":"top_function","action":"agenda"}
	await scene.act(action)
	assert(agenda.events.pop_front()=={"op":"agenda","day":0})
	agenda.show_day({"day":6,"entries":[]})
	await scene.act(action)
	assert(agenda.events.is_empty() and agenda.days.get_child(4).button_pressed)
	agenda.select(3)
	assert(agenda.events.pop_front().day==3)
	agenda.panel.hide()

func check_welfare(scene,driver):
	var panel = scene.view.welfare
	var progress = scene.view.query_progress
	await scene.act({"op":"top_function","action":"first_recharge"})
	assert(panel.events.size()==1 and panel.first_recharge)
	await scene.act({"op":"top_function","action":"welfare"})
	assert(panel.events.is_empty() and panel.first_recharge)
	assert(progress.visible and progress.waiting==637)
	assert(driver.sent.pop_front()==[637,"7".to_utf8_buffer()])
	var bonus := Codec.encode("rechage_acitivty",{3:{1:[{1:37,2:2}],4:"1:0"}})
	driver.ingest(Frames.frame(637,bonus))
	progress.finish(driver.welfare.replied)
	panel.receive(driver.welfare.snapshot(),{"37":{"Name":"Test"}})
	assert(not progress.visible and panel.bonus_page==1)
	panel.bonus_pages[1].cards[0].claim.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[638,"7:1:-1".to_utf8_buffer()])
	for category in [541,543,553,634,850]:
		panel.choose(category)
		await scene.act(panel.events.pop_front())
		assert(progress.waiting==category and driver.sent.pop_front()==[category,"7".to_utf8_buffer()])
	var rewards := [{1:37,2:1},{1:37,2:2}]
	var gifts := [{1:1,2:1,3:"37,1"}]
	var monthly := {1:false,2:1,3:"0",4:9,5:{1:[{1:1,2:"37,5"}]}}
	driver.ingest(Frames.frame(543,Codec.encode("seven_days_login",{1:[{1:rewards,2:14,3:1}],3:true,4:2})))
	driver.ingest(Frames.frame(541,Codec.encode("every_day_on_line_event",{2:true,3:[{1:1,2:300,3:rewards}],4:301})))
	driver.ingest(Frames.frame(634,Codec.encode("level_up_gift_config",{1:gifts,2:[0]})))
	driver.ingest(Frames.frame(553,Codec.encode("total_day_login_series",{1:gifts,3:true,4:2})))
	progress.finish(driver.welfare.replied)
	assert(progress.waiting==850)
	driver.ingest(Frames.frame(850,Codec.encode("yue_ka_data",monthly)))
	progress.finish(driver.welfare.replied)
	panel.receive(driver.welfare.snapshot(),{"37":{"Name":"Test"}})
	assert(not progress.visible)
	for category in [541,543,553,634]:
		panel.choose(category)
		if category in [541,543]:
			panel.claim.pressed.emit()
		else:
			panel.milestones.cards[0].claim.pressed.emit()
		await scene.act(panel.events.pop_front())
		var payload := "7" if category in [541,543] else "7:1"
		assert(driver.sent.pop_front()==[category+1,payload.to_utf8_buffer()])
	# Túi thiếu ô trống: máy chủ từ chối, nút Nhận sáng lại và bấm được ngay (KiemTheMobile#352).
	# Thưởng cấp: máy chủ mới trả 5, bản cũ trả -101.
	for refusal in [[541,"7:-1:0:301:"],[543,"7:-1:0:2:37,1"],[553,"7:1:-3"],[634,"5:1"],[634,"-101:1"]]:
		panel.choose(refusal[0])
		var button:Button = panel.milestones.cards[0].claim if refusal[0] in [553,634] else panel.claim
		assert(button.disabled)
		driver.ingest(Frames.frame(refusal[0]+1,refusal[1].to_utf8_buffer()))
		panel.receive(driver.welfare.snapshot(),{"37":{"Name":"Test"}})
		assert(not button.disabled and not driver.welfare.snapshot())
		button.pressed.emit()
		await scene.act(panel.events.pop_front())
		assert(button.disabled and driver.sent.pop_front()[0]==refusal[0]+1 and panel.events.is_empty())
	# Đã nhận rồi thì nút khóa luôn.
	for reply in [[554,"7:1:-2"],[635,"-103:1"]]:
		driver.ingest(Frames.frame(reply[0],reply[1].to_utf8_buffer()))
		assert(not driver.welfare.snapshot() and panel.award_pages[reply[0]-1].cards[0].claim.disabled)
	# Số ngày hiện ra là số thật, giữ nguyên sau khi nhận dù máy chủ trả lời số thật (bản cũ, có thể quá 7) hay số cộng 1 (KiemTheMobile#353).
	var weekly = panel.daily_pages[543]
	for days in [1,2,12]:
		assert(weekly.footer.get_parsed_text().contains("liên tiếp 1 ngày"))
		driver.welfare.tabs[543].receive(543,Codec.encode("seven_days_login",{1:[{1:rewards,2:14,3:1}],3:true,4:2}),12,[],1000)
		panel.receive(driver.welfare.snapshot(1000,0.0),{"37":{"Name":"Test"}})
		assert(not panel.claims[543].disabled)
		driver.ingest(Frames.frame(544,("7:1:1:%d:37,1"%days).to_utf8_buffer()))
		panel.receive(driver.welfare.snapshot(1000,0.0),{"37":{"Name":"Test"}})
		assert(panel.views[543].rolling)
		panel.receive(driver.welfare.snapshot(1000,7.1),{"37":{"Name":"Test"}})
		assert(not panel.views[543].rolling and panel.claims[543].disabled and weekly.footer.get_parsed_text().contains("liên tiếp 1 ngày"))
	driver.ingest(Frames.frame(542,"7:1:1:301:37,1".to_utf8_buffer()))
	panel.receive(driver.welfare.snapshot(),{"37":{"Name":"Test"}})
	assert(panel.views[541].rolling and panel.claims[541].disabled)
	panel.choose(850)
	panel.buy.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[811,PackedByteArray()])
	monthly[1] = true
	driver.ingest(Frames.frame(850,Codec.encode("yue_ka_data",monthly)))
	panel.receive(driver.welfare.snapshot(),{"37":{"Name":"Test"}})
	panel.monthly.cells[0].box.pressed.emit()
	panel.claim.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[851,"7:1".to_utf8_buffer()])
	assert(panel.claim.disabled)
	driver.ingest(Frames.frame(851,"7:5:1".to_utf8_buffer()))
	panel.receive(driver.welfare.snapshot(),{"37":{"Name":"Test"}})
	assert(panel.claim.visible and not panel.claim.disabled)
	panel.claim.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[851,"7:1".to_utf8_buffer()])
	# Ưu đãi nạp: nút không khóa khi bấm nên bị từ chối vẫn bấm lại được.
	panel.choose(637)
	driver.ingest(Frames.frame(638,"-20:1:0".to_utf8_buffer()))
	assert(not driver.welfare.snapshot() and not panel.bonus_pages[1].cards[0].claim.disabled)
	panel.bonus_pages[1].cards[0].claim.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[638,"7:1:-1".to_utf8_buffer()])
	panel.dismiss()
	await scene.act(panel.events.pop_front())
	assert(not progress.visible and not driver.welfare.tabs and not driver.sent)
	driver.ingest(Frames.frame(637,bonus))
	assert(not driver.welfare.snapshot())

func check_shells(scene,driver):
	scene.field.visuals.circle = {"BetRates":{"Bet_2":1,"Bet_10":5},"TreasurePosition":[],"Cells":[],"ExchangeSeashells":[]}
	var panel = scene.view.shells
	await scene.act({"op":"top_function","action":"shells"})
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[50072,"0:-1".to_utf8_buffer()])
	driver.ingest(Frames.frame(50072,"0:1:800:-1:4:10:1:0:0:1"))
	receive_boards(scene)
	var shells = scene.game.world.events.shells
	assert(panel.panel.visible and panel.selected()==10)
	# An exchange result adds the one history line through the real receive path.
	shells.receive({"kind":3,"success":true,"number":5,"enabled":shells.enabled},{})
	driver.ingest(Frames.frame(50072,"0:1:900:-1:2:2:0:1:1:0"))
	receive_boards(scene)
	assert(shells.history.size()==1 and shells.pos==4 and shells.storage==800)
	assert(panel.selected()==10 and panel.actions[1].disabled and not panel.actions[2].disabled)
	panel.panel.hide()
	scene.game.desk.surface = scene.surface()
	scene.game.world.events.receive_shells({"kind":1})
	scene.settle()
	assert(not panel.panel.visible)
	driver.ingest(Frames.frame(50072,"0:1:900:-1:2:2:0:1:1:0"))
	receive_boards(scene)
	assert(panel.selected()==2 and not shells.history and shells.storage==900)
	panel.panel.hide()

func check_boards(scene,driver):
	var board = scene.view.board
	var codes := {20:50064,21:50081,50:50124}
	for id in codes:
		board.accept(50063,{1:id,2:1})
		board.buttons[id].pressed.emit()
		await scene.act(board.events.pop_front())
		assert(driver.sent.pop_front()==[codes[id],PackedByteArray()])
		board.accept(50063,{1:id,2:0})
	board.accept(50063,{1:20,2:1})
	board.team.pressed.emit()
	await scene.act(board.events.pop_front())
	assert(driver.sent.pop_front()==[50020,PackedByteArray()])
	await scene.act({"op":"top_function","action":"prayer"})
	await scene.act(scene.view.prayer.events.pop_front())
	assert(driver.sent.pop_front()==[50135,"0".to_utf8_buffer()])
	assert(not driver.sent)
