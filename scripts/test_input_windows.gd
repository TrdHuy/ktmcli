extends "test_map_actions.gd"

const Packet = preload("res://src/infra/network/driver/submission.gd")

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.infra.session.driver
	driver.character = {1:7,5:20}
	var form = scene.ui.submission
	scene.game.items = {"106":{"Name":"A"},"107":{"Name":"B","IsEquip":true}}
	scene.game.capacity = 36
	var goods := [{1:37,2:106,3:-1,4:0,7:0,9:2,10:0,11:1},{1:64,2:107,3:-1,4:0,7:0,9:1,10:0,11:2}]
	var items := Packet.open(50078,Codec.encode("g2_c_input_items",{1:"Items",4:"A"}))
	var gear := Packet.open(50079,Codec.encode("g2_c_input_equip_and_materials",{1:"Gear",4:false,5:"B"}))
	var gift := {"name":"UIGiftCode","open":true}
	var duplicate := items.duplicate()
	duplicate.tag = "C"
	scene.receive_inputs([items],goods)
	assert(form.visible and not form.equipment.visible)
	scene.submission.put(37)
	scene.render_submission()
	form.confirm()
	var stale:Dictionary = form.events.pop_front()
	scene.receive_inputs([duplicate],goods)
	assert(form.accepts(stale) and scene.submission.request.tag=="A")
	scene.receive_inputs([gift],goods)
	assert(form.code.visible)
	form.code.text = "PENDING"
	scene.receive_inputs([gear,duplicate,gift],goods)
	assert(form.equipment.visible and not form.code.visible)
	await scene.handle(stale)
	assert(driver.sent.is_empty() and scene.submission.request.tag=="B")
	scene.submission.put(64)
	scene.render_submission()
	form.confirm()
	await scene.handle(form.events.pop_front())
	assert(not form.visible and driver.sent.size()==1 and driver.sent[0][0]==50079)
	var packed = Codec.decode("c2_g_input_equip_and_materials",driver.sent.pop_front()[1])
	assert(packed[1][1]==64 and packed[3]=="B")
	scene.receive_inputs([],goods)
	assert(form.code.visible and form.code.text=="PENDING")
	form.close.pressed.emit()
	goods[0][9] = 1
	scene.receive_inputs([],goods)
	assert(not form.code.visible and not form.accepts(stale))
	assert(scene.submission.request.tag=="A" and scene.submission.view().placed[0].count==1)
	form.confirm()
	var submit = form.events.pop_front()
	await scene.handle(submit)
	await scene.handle(submit)
	assert(driver.sent.size()==1 and driver.sent[0][0]==50078)
	packed = Codec.decode("c2_g_input_items",driver.sent.pop_front()[1])
	assert(packed[1][0][1]==37 and packed[1][0][9]==1 and packed[2]=="A")
	scene.receive_inputs([items],goods)
	scene.submission.put(37)
	scene.receive_inputs([gear],goods)
	form.close.pressed.emit()
	scene.receive_inputs([],[])
	assert(scene.submission.view().placed.is_empty() and form.visible)
	form.confirm()
	await scene.handle(form.events.pop_front())
	assert(driver.sent.is_empty() and form.visible)
	scene.receive_inputs([gift,gear],goods)
	scene.input_windows.clear()
	form.hide()
	scene.receive_inputs([],goods)
	assert(not form.visible and scene.input_windows.stack.is_empty())
	var pin := {2:2,4:"",5:[],"pin":true}
	scene.ui.present_prompt(pin)
	var box = scene.ui.pin_box
	box.edit.text = "001"
	scene.ui.present_prompt({1:2,2:2,4:"Question",5:[]})
	scene.ui.present_prompt(pin)
	assert(box.edit.text=="001" and box.edit.secret and scene.ui.message_box.visible)
	box.reply(false)
	assert(box.edit.text.is_empty() and not box.visible and scene.ui.message_box.visible)
	scene.ui.present_prompt(pin)
	box.edit.text = "001002"
	box.reply(true)
	assert(not box.visible and box.edit.text.is_empty() and box.events.size()==1)
	var events:Array = scene.ui.drain()
	assert({"op":"second_password","value":"001002"} in events and box.events.is_empty())
	assert(scene.ui.message_box.visible and not scene.ui.message_box.edit.secret)
	assert(driver.sent.is_empty())
	scene.free()
	print("PASS input windows preserve tags, quantities, draft and independent lifetimes")
	quit()
