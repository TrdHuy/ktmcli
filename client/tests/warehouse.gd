extends RefCounted

class Sender:
	var role_id := 9
	var role_name := "Visitor"
	var character := {1:9,7:51,42:13,27:[]}
	var tips := []
	var frames := []
	var chat := PackedByteArray()
	func submit(service,data:Dictionary) -> bool:
		var packet:Array = service.request(data,character,role_id,role_name,tips)
		return not packet or (write_frame(packet[1])==OK if packet[0]==159 else send_text(packet[0],packet[1]))
	func send_text(command:int,body:String) -> bool:
		frames.append([command,body])
		return true
	func write_frame(packet:PackedByteArray) -> Error:
		for i in packet.size():
			packet[i] ^= 0x8c
		assert(packet.decode_u16(4)==159)
		chat = packet.slice(11)
		return OK

class Field:
	var alive := true
	var conditions
	var items := {"77":{"IsEquip":false,"IsMedicine":true}}
	var inventory := {"slots":{0:{1:30}}}
	func action_allowed() -> bool:
		return true
	func describe_item(row:Dictionary,count:int) -> Dictionary:
		return {"source":row,"db":row[1],"name":"Sample","count":count,"id":row[2],"icon":[]}
	func bag() -> Dictionary:
		return {"slots":{0:describe_item({1:30,2:77,3:-1,7:0,9:6,10:0,11:0},6)},"capacity":12}

static func run(root,store_script,model,view,codec):
	var driver := Sender.new()
	var field := Field.new()
	field.conditions = field
	var service = store_script.new()
	var panel = view.new()
	root.add_child(panel)
	var item := {1:31,2:77,3:-1,7:1,9:4,11:0}
	var body := PackedByteArray()
	for value in [item,{1:11,2:77,3:-1,7:1,9:1,11:100},{1:12,2:77,3:-1,7:0,9:2,11:1},{1:13,2:77,3:1,7:1,9:2,11:2}]:
		codec.append_value(body,1,"goods_data",value)
	service.receive(206,body,driver.character,driver.tips)
	var state:Dictionary = service.snapshot(driver.character)
	assert(state.open and state.changed and state.rows.size()==4)
	assert(not service.snapshot(driver.character).open)
	var session := {"local_id":9,"money":51,"bag_events":[],"warehouse":state}
	var data:Dictionary = model.screen(field,session)
	assert(data.store.slots.size()==1 and data.store.capacity==100)
	panel.display(data,{},"Friend")
	assert(panel.visible and panel.grids[1].get_child_count()==100)
	assert(panel.grids[1].get_child(1).disabled)
	assert(driver.submit(service,{"action":"sort"}) and driver.frames.is_empty())
	driver.character[27].append({1:30,2:77,3:-1,7:0,9:6,10:0,11:0})
	assert(driver.submit(service,{"action":"sort"}) and driver.frames.pop_front()==[244,"9"])
	for site in [0,1]:
		panel.grids[site].get_child(0).pressed.emit()
		var inspection:Dictionary = panel.events.pop_front()
		assert(inspection.op=="inspect_item" and inspection.row[1]==30+site)
		assert(inspection.actions.size()==2 and inspection.actions[1].label=="Quảng bá")
		assert(inspection.actions[0].label==("Lấy ra" if site else "Cất vào"))
		var intent:Dictionary = inspection.actions[0].intent
		assert(intent.op=="bag_action" and intent.warehouse)
		panel.state.can_move = false
		panel.act(intent)
		assert(panel.events.is_empty() and panel.note.text.contains("khống chế"))
		panel.state.can_move = true
		panel.act(intent)
		var command:Dictionary = panel.events.pop_front()
		var original:Dictionary = service.rows[0] if site else driver.character[27][0]
		for key in [1,2,7,9,11]:
			original[key] += 1
			assert(driver.submit(service,command) and driver.frames.is_empty())
			assert(driver.tips.pop_front()=="Vật phẩm không tồn tại!")
			original[key] -= 1
		assert(service.request(command,driver.character,10,"Other",driver.tips).is_empty())
		assert(driver.tips.pop_front()=="Vật phẩm không tồn tại!")
		assert(driver.submit(service,command))
		assert(driver.frames.pop_front()==[131,"9:3:31:77:-1:0:4:-1:" if site else "9:3:30:77:-1:1:6:-1:"])
	for sign in [1,-1]:
		panel.money(sign)
		assert(panel.popup.dialog.edit.text=="1" and panel.popup.dialog.high==(51 if sign>0 else 13))
		panel.popup.dialog.edit.text = "5"
		panel.popup.dialog.accept.pressed.emit()
		assert(driver.submit(service,panel.events.pop_front()))
		assert(driver.frames.pop_front()==[762,"9:%d"%(sign*5)])
		assert(driver.character[42]==13)
		assert(driver.submit(service,{"action":"money","amount":100*sign}))
		assert(driver.frames.is_empty() and driver.tips.pop_front().contains("không đủ"))
	panel.money(1)
	panel.popup.dialog.edit.grab_focus()
	panel.popup.dialog.edit.text = "17"
	panel.popup.dialog.accept.pressed.emit()
	assert(driver.submit(service,panel.events.pop_front()))
	assert(driver.frames.pop_front()==[762,"9:17"])
	panel.state.money = 0
	panel.money(1)
	assert(not panel.popup.dialog.visible and panel.note.text.contains("Không có bạc"))
	service.receive(764,"9:20".to_utf8_buffer(),driver.character,driver.tips)
	assert(driver.character[42]==20)
	for result in [-3,-2,-1,0,1,8]:
		service.receive(762,("9:%d"%result).to_utf8_buffer(),driver.character,driver.tips)
		assert(driver.tips.size()==1 and not driver.tips.pop_front().is_empty())
	panel.grids[1].get_child(0).pressed.emit()
	var sharing:Dictionary = panel.events.pop_front().actions[1].intent
	panel.act(sharing)
	assert(panel.advertisement.channel.item_count==5)
	panel.advertisement.preview.pressed.emit()
	assert(panel.advertisement.inspection=={"op":"inspect_item","row":panel.grids[1].get_child(0).entry.source})
	panel.advertisement.ok.pressed.emit()
	assert(panel.events.is_empty() and panel.advertisement.warning.contains("quảng bá"))
	panel.advertisement.channel.select(4)
	panel.display(data,{},"Changed")
	panel.advertisement.content.text = "<b>Test</b>"
	panel.advertisement.ok.pressed.emit()
	assert(driver.submit(service,panel.events.pop_front()))
	var chat = codec.decode("sprite_chat",driver.chat)
	assert(chat[2]=="Changed" and chat[3]=="Test" and chat[4]==7 and chat[5][0][1]==31)
	panel.act(sharing)
	panel.advertisement.channel.select(4)
	panel.display(data,{},"")
	panel.advertisement.content.text = "No recipient"
	panel.advertisement.ok.pressed.emit()
	assert(panel.events.is_empty() and panel.advertisement.warning.contains("kênh Chat"))
	var delta := PackedByteArray()
	var values := [0,3,31,-1,0,4,3,0]
	for i in values.size():
		codec.append_value(delta,i+1,"int",values[i])
	assert(service.change(driver.character,delta).row[7]==0)
	assert(driver.character[27].size()==2 and service.rows.size()==3)
	var add = codec.decode("add_goods_data",codec.encode("add_goods_data",{1:9,2:40,3:77,5:2,7:1,8:1,9:"01$50",11:3,13:-1}))
	var event:Dictionary = service.add(driver.character,add)
	assert(event.row[7]==1 and event.row[6]=="01:50" and event.amount==2)
	service.receive(244,PackedByteArray(),driver.character,driver.tips)
	session.warehouse = service.snapshot(driver.character)
	assert(not session.warehouse.open and session.warehouse.changed)
	panel.display(model.screen(field,session),{},"")
	assert(panel.grids[1].get_child(0).disabled)
	panel.act(sharing)
	assert(panel.note.text=="Vật phẩm không tồn tại!" and panel.events.is_empty())
	panel.hide()
	panel.act(sharing)
	assert(panel.events.is_empty())
	panel.free()
	field.conditions = null
	service.clear()
	print("PASS warehouse slots, transfers, balances, chat attachment and server notifications")
