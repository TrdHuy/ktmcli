# Phúc lợi, vòng quay, cầu nguyện, vỏ sò và bảng hoạt động.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_resource_bonus,
		check_offline_maps,
		check_welfare,
		check_daily,
		check_bonuses,
		check_monthly,
		check_school,
		check_charts,
		check_prayer,
		check_draw,
		check_rounds,
		check_rewards,
		check_reward_hint]

func pack_cases() -> Array[Callable]:
	return [check_shells]

func check_charts():
	const Proto = preload("res://src/infra/network/proto.gd")
	const Charts = preload("res://src/infra/network/boards.gd")
	var ui = preload("res://src/ui/event_board.gd").new()
	root.add_child(ui)
	for id in [20,21,50]:
		ui.accept(50063,{1:id,2:1})
		assert(ui.launch.visible)
		ui.launch.pressed.emit()
		assert(ui.events.pop_back().event==id)
		ui.accept(50063,{1:id,2:0})
		assert(not ui.launch.visible)
	for code in [50064,50081]:
		var rows := [{1:1,2:"Guest",5:3},{1:9,2:"Self"}]
		var packet := Proto.encode(Charts.TYPES[code],{1:rows})
		ui.accept(code,Charts.decode(code,packet))
		assert(ui.chart.list.item_count==1 and ui.chart.heading.text.contains("9"))
		assert(ui.chart.get_index()>ui.panel.get_index() and ui.chart.get_index()>ui.streak.get_index())
		assert(ui.chart.list.get_item_text(0).contains("Guest"))
	ui.accept(50081,Charts.decode(50081,Proto.encode("faction_pvp_ranking_info",{4:1,3:[{1:"A",2:"B",4:1,5:2}]})))
	assert(ui.chart.list.get_item_text(0).contains("Đài 2"))
	ui.accept(50124,Charts.decode(50124,Proto.encode("guild_war_report",{1:{1:9},2:[{1:"Guest",2:3}],3:[{1:"M",2:10,3:1}]})))
	assert(ui.chart.list.item_count==2)
	assert(Charts.decode(26,PackedByteArray())==null)
	var body := PackedByteArray()
	Proto.append_value(body,1,"team_battle_info",{2:"Team",5:7,8:1})
	ui.accept(26,Charts.decode(26,body))
	assert(ui.chart.list.get_item_text(0).contains("Team"))
	preload("res://tests/standings_rows.gd").check(ui,Proto,Charts)
	ui.reset()
	assert(not ui.chart.visible)
	ui.free()

func check_prayer():
	preload("res://tests/activity_results.gd").run(AidTransport,preload("res://tests/social_wire.gd"),preload("res://src/game/prayer.gd"))
	const Packet = preload("res://src/infra/network/prayer.gd")
	var spin = preload("res://src/game/prayer.gd").new()
	var panel = preload("res://src/ui/prayer.gd").new()
	root.add_child(panel)
	assert(Packet.decode("1:2:3".to_utf8_buffer()).is_empty())
	var opening := Packet.decode("0:1_3:0:1:2".to_utf8_buffer())
	spin.apply(opening,20)
	assert(spin.target==164 and spin.selected==3)
	panel.display(opening,spin.describe(opening,[],{},{}))
	assert(panel.panel.visible and not panel.begin.disabled and panel.take.disabled)
	assert(panel.history.get_parsed_text()=="Kim - Thủy")
	for fps in [15,30,60,120]:
		for slot in range(1,6):
			var state := Packet.decode(("1:3:%d:1_2_0_0_0:1:0:1"%slot).to_utf8_buffer())
			spin.apply(state,51)
			panel.lock()
			assert(panel.begin.disabled and panel.take.disabled)
			for i in fps*40:
				spin.step(1.0/fps)
				if not spin.rolling:
					break
			assert(not spin.rolling and spin.angle()==(slot-1)*72+51)
			assert(spin.position(360-int(spin.angle()))==slot)
			panel.display(state,spin.describe(state,[],{},{}))
			assert(panel.history.get_parsed_text()=="Kim - Mộc" and not panel.take.disabled)
	var cleared := Packet.decode("2:0".to_utf8_buffer())
	spin.apply(cleared,50)
	panel.display(cleared,spin.describe(cleared,[],{},{}))
	assert(spin.target==0 and panel.begin.disabled and panel.take.disabled)
	panel.free()

func check_draw():
	preload("res://tests/prize_draw.gd").run(root,preload("res://src/game/prize_draw.gd"),preload("res://src/ui/prize_draw.gd"),preload("res://src/infra/network/session.gd"),preload("res://src/infra/network/core_special_events.gd"))
	const Proto = preload("res://src/infra/network/proto.gd")
	var model = preload("res://src/game/prize_draw.gd").new()
	var panel = preload("res://src/ui/prize_draw.gd").new()
	root.add_child(panel)
	var items := {"106":{"Name":"Example"}}
	var rows := []
	for i in 28:
		rows.append({1:106,2:i+1,3:2})
	var source := Proto.encode("g2_c_lucky_circle",{1:rows,2:0,3:[0]})
	var data = Proto.decode("g2_c_lucky_circle",source)
	assert(model.receive(data,items,3))
	panel.display(model.view(),true)
	assert(panel.begin.disabled and not panel.claim.disabled and panel.cells.size()==28)
	assert(not model.request(1,1))
	assert(model.request(2,1).action==2)
	assert(model.receive({2:0,3:[2]},items,3))
	assert(model.history[0].qty==1)
	for method in [1,2,3]:
		for target in 28:
			assert(model.request(1,method).method==method and not model.request(1,method))
			assert(model.receive({2:target,3:[1,2]},items,method+2))
			assert(not model.request(2,method))
			for i in 28*(method+2)+target:
				assert(model.step(1.0))
			assert(model.index==target and model.claim)
			assert(model.request(2,method).action==2)
			assert(model.receive({2:target,3:[2]},items,3))
			assert(model.history[-1].qty==target+1)
	panel.display(model.view())
	assert(panel.history.item_count==85 and not panel.begin.disabled)
	assert(model.receive({2:0,3:[3,0,0]},items,3) and not model.begin)
	assert(not model.receive({1:[],2:0,3:[0]},items,3))
	panel.free()

func check_rounds():
	const Packet = preload("res://src/infra/network/rounds.gd")
	var panel = preload("res://src/ui/rounds.gd").new()
	root.add_child(panel)
	var items := {"106":{"Name":"Sample"}}
	assert(Packet.decode("1:106:9".to_utf8_buffer()).is_empty())
	panel.display(Packet.decode("0:106_1|106_2|106_1|888_3".to_utf8_buffer()),items)
	assert(panel.cells.size()==20 and panel.pool.size()==3)
	panel.choose(0)
	assert(panel.events.pop_front().action==0)
	panel.display(Packet.decode("1:106_1:12:1".to_utf8_buffer()),items)
	assert(not panel.pool[0] and panel.pool[2]==[106,1])
	panel.choose(3)
	assert(panel.events.is_empty())
	panel.choose(0)
	panel.choose(2)
	assert(panel.events.pop_front().action==1 and panel.events.pop_front().action==2)
	panel.display(Packet.decode("2".to_utf8_buffer()),items)
	for code in [3,4]:
		panel.choose(code)
		assert(panel.events.pop_front().action==code)
	panel.choose(-1)
	panel.confirm.dialog.accept.pressed.emit()
	assert(panel.events.pop_front().action==-1)
	panel.display(Packet.decode("-1".to_utf8_buffer()),items)
	assert(not panel.visible)
	panel.free()

func check_shells():
	preload("res://tests/shells.gd").run(root,preload("res://src/game/shells.gd"),preload("res://src/ui/shells.gd"),preload("res://src/infra/network/shells.gd"),preload("res://src/infra/network/session.gd"),preload("res://src/infra/network/core_special_events.gd"))
	const Shells = preload("res://src/game/shells.gd")
	const Packet = preload("res://src/infra/network/shells.gd")
	assert(Shells.item_name({},746)=="[lb]]")
	var world := ZIPReader.new()
	assert(world.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var items:Dictionary = JSON.parse_string(world.read_file("items.json").get_string_from_utf8())
	world.close()
	assert(Shells.item_name(items,745)=="[lb]"+items["745"].Name+"]")
	assert(items["746"].Name=="Vỏ sò vàng")
	var wheel = Shells.new()
	var panel = preload("res://src/ui/shells.gd").new()
	root.add_child(panel)
	assert(Packet.read("1:1:2".to_utf8_buffer()).is_empty())
	var data := Packet.read("0:1:5200000000:-1:21:0:1:0:0:1".to_utf8_buffer())
	wheel.receive(data,items)
	assert(wheel.storage==5200000000 and wheel.bet==2)
	panel.display({"enabled":wheel.enabled,"stage":-1,"bet":wheel.bet,"pos":21,"owned":0,
		"storage":wheel.storage,"reward":"","history":[]},true)
	assert(panel.panel.visible and panel.selected()==2 and panel.actions[2].disabled)
	assert(not wheel.request(1,1) and wheel.request(1,10).bet==10 and not wheel.request(1,10))
	wheel.receive(Packet.read("1:1:21:2000:2:0:0:1:1:0:120:1".to_utf8_buffer()),items)
	assert(not wheel.advance(0.5) and wheel.advance(0.5) and wheel.pos==0 and not wheel.enabled[2])
	assert(wheel.advance(1.0) and wheel.pos==1 and wheel.enabled[2] and wheel.stage==0)
	var config := {"BetRates":{"Bet_10":5},"TreasurePosition":[3.0],"ExchangeSeashells":[{"Value":50}],
		"Cells":[{"Position_1":[1.0],"Position_2":[],"Position_3":[],"Type":1,"Name":"Coin","ValuesByStage":[10000]}]}
	panel.award.text = wheel.reward(config,items)
	assert(panel.award.get_parsed_text()=="Nhận được 5 Vạn Bạc khóa hoặc đổi được 5 [Vỏ sò vàng]")
	assert(wheel.stages(config,items)==["1 Vạn Coin"])
	panel.labels = wheel.stages(config,items)
	panel.current = 0
	panel.rates = config.BetRates
	panel.bets[1].button_pressed = true
	assert(panel.prizes[0].text=="1 Vạn Coin x5" and panel.borders[0].visible and not panel.prizes[1].visible)
	panel.highlight(1,true)
	assert(panel.trails[1].modulate.a==1)
	panel.highlight(2,false)
	assert(panel.highlights[1].modulate.a==0 and panel.highlights[2].modulate.a>0)
	assert(wheel.request(2,10).bet==-1 and not wheel.request(3,10))
	wheel.receive(Packet.read("2:0:0:1:1:0".to_utf8_buffer()),items)
	assert(wheel.enabled[3] and wheel.stage==0)
	wheel.receive(Packet.read("3:1:1:0:0:1:5".to_utf8_buffer()),items)
	panel.history.append_text(wheel.history[-1])
	assert(wheel.reward(config,items)=="" and panel.history.get_parsed_text()=="Đổi được 5 [Vỏ sò vàng].")
	panel.free()

func check_welfare():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/welfare.gd").new()
	var panel = preload("res://src/ui/welfare.gd").new()
	root.add_child(panel)
	var tips := []
	for kind in [634,553]:
		panel.choose(kind)
		assert(driver.request(panel.events.pop_front(),9)==[kind,"9"])
		var page := {1:[{1:15,2:2,3:"37,2"},{1:16,2:1},{1:17,2:10}]}
		if kind==634:
			page[2] = [0,2]
		else:
			page.merge({3:true,4:3,5:65536})
		driver.receive(kind,Proto.encode("level_up_gift_config" if kind==634 else "total_day_login_series",page),3,tips)
		panel.receive(driver.snapshot(),{"37":{"Name":"Food"}})
		var first = panel.milestones.cards[0]
		assert(first.goods[0].label=="Food ×2" and not first.claim.disabled)
		assert(panel.rows[1].state==2 and panel.rows[2].state==0)
		first.claim.pressed.emit()
		var claim = panel.events.pop_front()
		assert(driver.request(claim,9)==[kind+1,"9:15"])
		driver.receive(kind+1,("-103:15" if kind==634 else "9:15:-2").to_utf8_buffer(),3,tips)
		assert(tips.pop_back() and driver.request(claim,9))
		driver.receive(kind+1,("1:15" if kind==634 else "9:15:1").to_utf8_buffer(),3,tips)
		panel.receive(driver.snapshot(),{})
		assert(first.claim.disabled and not driver.request(claim,9))
	preload("res://tests/welfare_slots.gd").check(panel,driver,Proto)
	for tabs in ["welfare_tabs","core_welfare_tabs"]:
		preload("res://tests/welfare_slots.gd").ripen(panel,load("res://src/infra/network/%s.gd"%tabs).new(),Proto)
	preload("res://tests/welfare_hints.gd").check(panel,driver,Proto)
	preload("res://tests/milestones.gd").check(panel)
	preload("res://tests/welfare_tabs.gd").check(panel,preload("res://src/infra/network/welfare_tabs.gd").new(),Proto)
	panel.free()

func check_daily():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/welfare.gd").new()
	for code in [541,543]:
		var schema := "every_day_on_line_event" if code==541 else "seven_days_login"
		var first := 300 if code==541 else 1
		var goods := [{1:37,2:5}]
		var page := {2:true,3:[{1:2,2:600,3:goods},{1:1,2:first,3:goods}]} if code==541 else {1:[{1:goods,2:14,3:first},{1:goods,2:18,3:2}],3:true}
		var claim := {"action":"claim","kind":code}
		assert(driver.request({"action":"open","kind":code},9)==[code,"9"])
		for seconds in [first,first+(1 if code==541 else 2)]:       # quà ngày 2 mở khi số lúc mở bảng lớn hơn mốc đã nhận cộng 1
			page[4] = seconds
			driver.receive(code,Proto.encode(schema,page),3,[],100)
			assert(driver.snapshot(100).rows.size()==2)
			assert(driver.request(claim,9)==([] if seconds==first else [code+1,"9"]))
		driver.receive(code+1,"9:1:1:700:37,3".to_utf8_buffer(),3,[],100)
		assert(driver.snapshot(101).rolling and not driver.request(claim,9))
		assert(not driver.snapshot(7099))
		var rows:Array = driver.snapshot(7100).rows
		assert(rows[0 if code==541 else 1].state==1)
		assert(rows[1 if code==541 else 0].goods=="37,3")
		driver.clear()

func check_bonuses():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/welfare.gd").new()
	var panel = preload("res://src/ui/welfare.gd").new()
	root.add_child(panel)
	var tips := []
	panel.choose(637)
	assert(driver.request(panel.events.pop_front(),9)==[637,"9"])
	var gifts := {1:[{1:13,2:50,3:"37,2"},{1:9,2:100,3:"37,3"}],2:"1,0:80"}
	var data := {1:gifts,2:gifts,3:{1:[{1:37,2:3}],4:"1:0"},4:gifts}
	driver.receive(637,Proto.encode("rechage_acitivty",data),0,tips)
	panel.receive(driver.snapshot(),{"37":{"Name":"Food"}})
	assert(panel.rows.size()==7 and panel.recharge.visible)
	for i in [0,1,3,5]:
		panel.open_bonus([1,27,0,38,0,39][i])
		var button = panel.bonus_pages[panel.bonus_page].cards[0].claim
		button.pressed.emit()
		var claim:Dictionary = panel.events.pop_front()
		var activity:int = [1,27,0,38,0,39][i]
		assert(driver.request(claim,9)==[638,"9:%d:%d"%[activity,-1 if i==0 else 13]])
		driver.receive(638,("-20:%d:0"%activity).to_utf8_buffer(),0,tips)
		assert(tips.pop_back() and not driver.snapshot())
		driver.receive(638,("1:%d:"%activity+("2" if i==0 else "2,0")).to_utf8_buffer(),0,tips)
		panel.receive(driver.snapshot(),{})
		assert(button.disabled and not driver.request(claim,9))
		if i:
			assert(panel.rows[i+1].state==2)
	preload("res://tests/recharge.gd").check(panel,driver,Proto)
	panel.free()

func check_monthly():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/welfare.gd").new()
	var panel = preload("res://src/ui/welfare.gd").new()
	root.add_child(panel)
	var tips := []
	var data := {2:2,3:"10",4:27,5:{1:[{1:1,2:"37,2"},{1:2,2:"37,1"},{1:3,2:"37,4"}]}}
	panel.choose(850)
	assert(driver.request(panel.events.pop_front(),9)==[850,"9"])
	for owned in [false,true]:
		data[1] = owned
		driver.receive(850,Proto.encode("yue_ka_data",data),0,tips)
		panel.receive(driver.snapshot(),{})
		assert(panel.buy.visible and panel.buy.disabled==owned)
		assert(driver.request({"action":"buy","kind":850},9)==([] if owned else [811,""]))
		assert(panel.rows[0].state==2 and panel.rows[2].state==0)
		assert(panel.rows[1].state==int(owned))
	for result in [5,0]:
		panel.monthly.cells[1].box.pressed.emit()
		panel.claim.pressed.emit()
		var claim = panel.events.pop_front()
		assert(driver.request(claim,9)==[851,"9:2"])
		assert(not driver.request(claim,9))
		driver.receive(851,("9:%d"%result).to_utf8_buffer(),0,tips)
		panel.receive(driver.snapshot(),{})
		assert(panel.claim.disabled==(result==0))
	assert(tips.size()==1 and driver.monthly.state(2)==1)
	driver.monthly.data[3] = "1"
	assert(driver.monthly.state(2)==0)
	preload("res://tests/monthly.gd").check(panel)
	panel.free()

func check_school():
	const Proto = preload("res://src/infra/network/proto.gd")
	var identity = preload("res://src/infra/network/identity.gd").new()
	var role := {1:9,4:1,45:3,30:"-1|101|1401|-1|-1|-1|-1|-1|-1|-1",31:"123_1"}
	for actor in [12,9]:
		var change := {1:actor,2:5,3:2}
		identity.apply(50003,Proto.encode("role_faction_changed",change),role,{},{})
		if actor!=9:
			assert(role[4]==1 and role[45]==3 and role[31]=="123_1" and role[30].contains("101"))
	assert(role[4]==5 and role[45]==2 and role[31]=="-1_0")
	assert(role[30]=="-1|-1|-1|-1|-1|-1|-1|-1|-1|-1")

func check_resource_bonus():
	var bonus_panel = preload("res://src/ui/resource_bonus.gd").new()
	root.add_child(bonus_panel)
	preload("res://tests/resource_bonus.gd").check(bonus_panel)
	bonus_panel.free()

func check_offline_maps():
	await preload("res://tests/offline_maps.gd").check(preload("res://src/infra/content/offline_maps.gd"))

func check_rewards():
	var rewards = preload("res://src/ui/rewards.gd").new()
	for row in [[1,2],[2,1],[1,3],[3,0]]:
		rewards.push({"id":row[0],"count":row[1]})
	assert(rewards.take(0.25).is_empty())
	assert(rewards.take(0.25).count==5)
	rewards.push({"id":1,"count":7})
	assert(rewards.take(0.5).id==2)
	assert(rewards.take(0.5).count==7)
	assert(rewards.take(0.5).is_empty())
	rewards.push({"id":2,"count":2})
	rewards.clear()
	assert(rewards.take(0.5).is_empty())
	rewards.free()

func check_reward_hint():
	preload("res://tests/reward_hint.gd").run(root,preload("res://src/ui/rewards.gd").new())
