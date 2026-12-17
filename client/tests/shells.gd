extends RefCounted

class Link extends Node:
	var sent := []
	# The session routes the request through the driver's special events.
	var special_events = preload("res://infra/network/driver/core_special_events.gd").new()
	func send_text(code:int,value:String) -> bool:
		sent.append([code,value])
		return true

const ITEMS := {"745":{"Name":"Rương"},"746":{"Name":"Vỏ sò"},"186":{"Name":"Đá"}}

static func run(root,Shells,Board,Packet,Session):
	var model = Shells.new()
	var panel = Board.new()
	root.add_child(panel)
	var session = Session.new()
	session.driver.free()
	var link := Link.new()
	session.driver = link
	session.phase = "playing"
	var config := {"TreasurePosition":[3,14],"ExchangeSeashells":[],"Cells":[],"BetRates":{"Bet_2":1,"Bet_10":5,"Bet_50":25}}
	for i in 6:
		config.ExchangeSeashells.append({"Value":50*(i+1)})
	for i in 4:
		var value:int = [300,10000,60,186][i]
		config.Cells.append({"Position_1":[i+4],"Position_2":[],"Position_3":[],"Name":"A","Type":i,"ValuesByStage":[value,value,value,value,value,value]})
	session.perform("shells",model.request(0,-1))
	assert(link.sent[-1]==[50072,"0:-1"])
	for bet in [2,10,50]:
		model.receive(Packet.read("0:1:70:-1:21:0:1:0:0:1".to_utf8_buffer()),ITEMS)
		assert(not model.reward(config,ITEMS) and not model.history)
		panel.display({"stage":-1,"bet":2,"rates":config.BetRates,"pos":21,"storage":70,"enabled":model.enabled,"reward":"","owned":12,"history":[]},true)
		assert(panel.owned.text=="12" and panel.highlights.size()==22)
		assert(panel.highlights[6].position.x>panel.highlights[0].position.x)
		assert(panel.highlights[17].position.y>panel.highlights[0].position.y)
		assert(not model.request(1,0) and model.warning)
		panel.bets[1 if bet==2 else 0].button_pressed = true
		panel.bets[[2,10,50].find(bet)].button_pressed = true
		assert(panel.award.get_parsed_text()=="Cược %d vỏ sò."%bet)
		panel.actions[1].pressed.emit()
		var event:Dictionary = panel.events.pop_front()
		session.perform(event.op,model.request(event.action,event.bet))
		assert(link.sent[-1]==[50072,"1:%d"%bet] and not model.enabled.has(true))
		model.receive(Packet.read("1:1:21:300:5:0:0:1:1:0:50:1".to_utf8_buffer()),ITEMS)
		for i in 5:
			assert(not model.enabled.has(true))
			assert(model.advance(0.1))
		assert(model.pos==4 and model.history.size()==1 and model.enabled[2])
		panel.display({"stage":0,"revision":model.stage_version,"stages":model.stages(config,ITEMS),"pos":4,
			"storage":50,"enabled":model.enabled,"reward":model.reward(config,ITEMS),"owned":6,"history":model.history},false)
		assert(panel.history.get_parsed_text()=="Cược %d [Vỏ sò]."%bet)
		assert(panel.borders[0].visible and not panel.borders[1].visible)
		assert(panel.stars[5].get_child_count()==6 and panel.prizes[5].text=="300 A x%d"%config.BetRates["Bet_%d"%bet])
		assert(panel.award.get_parsed_text().contains("Tinh hoạt lực"))
		model.receive(Packet.read("1:1:4:50:10:1:0:1:1:0:50:0".to_utf8_buffer()),ITEMS)
		for step in 10:
			assert(model.advance(0.01))
		assert(model.pos==14 and model.history.size()==1 and model.stages(config,ITEMS)==panel.labels)
		session.perform("shells",model.request(2,-1))
		assert(link.sent[-1]==[50072,"2:-1"])
		model.receive(Packet.read("2:0:0:1:1:0".to_utf8_buffer()),ITEMS)
		assert(model.history.size()==1 and model.stage==1 and model.enabled[3])
		session.perform("shells",model.request(3,-1))
		assert(link.sent[-1]==[50072,"3:-1"])
		model.receive(Packet.read("3:1:1:0:0:1:13".to_utf8_buffer()),ITEMS)
		assert(not model.reward(config,ITEMS) and not model.stages(config,ITEMS))
	for i in 4:
		model.receive(Packet.read(("0:1:70:5:%d:50:1:0:0:1"%(i+4)).to_utf8_buffer()),ITEMS)
		var desc:String = model.reward(config,ITEMS)
		assert(desc.contains(["Tinh hoạt lực","Bạc khóa","Đồng khóa","Đá"][i]) and desc.contains("150"))
		model.receive(Packet.read(("2:1:1:0:0:1:%d:186:10000"%i).to_utf8_buffer()),ITEMS)
		assert(model.history[-1].contains(["Đá","Tinh hoạt lực","Bạc","Đồng khóa"][i]))
		if i>1:
			assert(model.history[-1].contains("1 Vạn"))
	for i in 25:
		model.receive(Packet.read(("3:1:1:0:0:1:%d"%i).to_utf8_buffer()),ITEMS)
	assert(model.history.size()==20 and model.history[0].contains("]5[") and model.history[-1].contains("]24["))
	model.receive(Packet.read("0:1:70:0:14:10:1:0:0:1".to_utf8_buffer()),ITEMS)
	assert(model.reward(config,ITEMS).contains("5 cái") and model.reward(config,ITEMS).contains("Rương"))
	model.receive(Packet.read("1:0:-1:1:0:0:1".to_utf8_buffer()),ITEMS)
	assert(model.reward(config,ITEMS)=="Chúc mừng bạn nhận được Bảo rương!")
	model.receive(Packet.read("1:1:-1:10:0:-1:1:0:0:1:10:1".to_utf8_buffer()),ITEMS)
	assert(model.pos==0 and model.reward(config,ITEMS).begins_with("Thật đáng tiếc"))
	panel.free()
	link.free()
	session.free()
	print("PASS seashell board, stages, treasure, history and 50072")
