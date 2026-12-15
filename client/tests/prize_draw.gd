extends RefCounted

class Capture extends Node:
	var sent := []
	func send_text(code:int,body:String) -> bool:
		sent.append([code,body])
		return true

static func run(root,Draw,PanelType,Session):
	var model = Draw.new()
	var panel = PanelType.new()
	root.add_child(panel)
	var session = Session.new()
	session.driver.free()
	var link := Capture.new()
	session.driver = link
	session.phase = "playing"
	var items := {"42":{"Name":"[b]Đá[/b]","Series":3}}
	var rows := []
	for i in 28:
		rows.append({1:42,2:i+1,3:i-1})
	rows[27][1] = 99
	rows[26][2] = 0
	assert(not model.request(1,1) and model.warning)
	assert(model.receive({1:rows,2:-1,3:[0]},items,3))
	panel.display(model.view(),true)
	assert(panel.cells[8].position.x>panel.cells[0].position.x)
	assert(panel.cells[14].position.y>panel.cells[8].position.y)
	assert(panel.cells[22].position.x==panel.cells[0].position.x)
	assert(panel.cells[27].position.y>panel.cells[0].position.y)
	assert(panel.cells[0].effect==-1 and panel.cells[8].effect==-1)
	for i in 7:
		assert(panel.cells[i+1].effect==i)
	assert(panel.cells[27].disabled and panel.cells[27].amount==28)
	assert(panel.award.get_parsed_text().contains("1000 Đồng"))
	panel.cells[1].pressed.emit()
	var preview:Dictionary = panel.events.pop_front()
	assert(preview.op=="inspect_item" and preview.row[1]==-1 and preview.row[2]==42 and preview.row[13]==3)
	for method in [1,2,3]:
		panel.methods[method-1].button_pressed = true
		panel.begin.pressed.emit()
		var order:Dictionary = panel.events.pop_front()
		assert(order.method==method)
		session.perform("draw",model.request(order.action,order.method))
		assert(link.sent[-1]==[50154,"1:%d"%method])
		panel.display(model.view())
		assert(panel.begin.disabled and panel.claim.disabled and panel.methods[0].disabled)
		assert(model.receive({2:2,3:[1,1]},items,3))
		panel.display(model.view())
		assert(panel.cells[0].pulse==0 and not panel.cells[2].highlighted)
		panel._process(0.11)
		assert(panel.cells[0].pulse==2)
		panel._process(0.11)
		assert(panel.cells[0].pulse==-1)
		assert(not model.step(0.001))
		for i in 86:
			assert(model.step(0.1))
			panel.display(model.view())
		assert(panel.cells[2].highlighted and not panel.claim.disabled)
		assert(panel.award.get_parsed_text()=="Nhận được 3 cái [[b]Đá[/b]]")
		panel.claim.pressed.emit()
		var take:Dictionary = panel.events.pop_front()
		session.perform("draw",model.request(take.action,take.method))
		assert(link.sent[-1]==[50154,"2"])
		assert(model.receive({2:2,3:[2]},items,3))
		panel.display(model.view())
		assert(panel.history.item_count==method and panel.cells[2].highlighted)
		assert(not panel.methods[0].disabled)
	panel.history.meta_clicked.emit(0)
	assert(panel.events.pop_front()==preview)
	for invalid in [26,27]:
		assert(model.receive({2:invalid,3:[2]},items,3))
		assert(model.history.size()==3)
	assert(model.receive({2:0,3:[3,1,1]},items,3))
	assert(not model.request(2,1) and model.warning.begins_with("Không có"))
	assert(model.receive({1:rows,2:27,3:[0]},items,3))
	assert(not model.request(1,1) and model.warning.begins_with("Hãy nhận"))
	panel.close.pressed.emit()
	assert(not panel.visible)
	assert(model.receive({1:rows,2:3,3:[0]},items,3))
	panel.display(model.view(),true)
	assert(panel.visible and panel.methods[0].button_pressed and panel.history.item_count==0)
	assert(panel.cells[3].highlighted and not panel.cells[2].highlighted)
	assert(panel.begin.disabled and not panel.claim.disabled)
	panel.free()
	link.free()
	session.free()
	print("PASS lucky board, previews, animations, history, 50154 payment and receipt")
