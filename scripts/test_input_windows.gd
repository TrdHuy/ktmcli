extends "test_map_actions.gd"

const Packet = preload("res://src/infra/network/submission.gd")

# Các cửa sổ nhập đồ server mở trong một khung hình.
func receive(scene,windows:Array,goods:Array):
	var desk = scene.game.desk
	desk.surface = scene.surface()
	desk.session.windows = windows
	desk.session.goods = goods
	scene.game.world.forge.receive_inputs()
	desk.session.windows = []
	scene.settle()

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.link.driver
	driver.character = {1:7,5:20}
	var form = scene.view.submission
	var forge = scene.game.world.forge
	scene.field.items = {"106":{"Name":"A"},"107":{"Name":"B","IsEquip":true}}
	scene.field.capacity = 36
	var goods := [{1:37,2:106,3:-1,4:0,7:0,9:2,10:0,11:1},{1:64,2:107,3:-1,4:0,7:0,9:1,10:0,11:2}]
	var items := Packet.open(50078,Codec.encode("g2_c_input_items",{1:"Items",4:"A"}))
	var gear := Packet.open(50079,Codec.encode("g2_c_input_equip_and_materials",{1:"Gear",4:false,5:"B"}))
	var gift := {"name":"UIGiftCode","open":true}
	var duplicate := items.duplicate()
	duplicate.tag = "C"
	receive(scene,[items],goods)
	assert(form.visible and not form.equipment.visible)
	forge.submission.put(37)
	forge.show_submission()
	scene.settle()
	form.confirm()
	var stale:Dictionary = form.events.pop_front()
	receive(scene,[duplicate],goods)
	assert(form.accepts(stale) and forge.submission.request.tag=="A")
	receive(scene,[gift],goods)
	assert(form.code.visible)
	form.code.text = "PENDING"
	receive(scene,[gear,duplicate,gift],goods)
	assert(form.equipment.visible and not form.code.visible)
	await scene.act(stale)
	assert(driver.sent.is_empty() and forge.submission.request.tag=="B")
	forge.submission.put(64)
	forge.show_submission()
	scene.settle()
	form.confirm()
	await scene.act(form.events.pop_front())
	assert(not form.visible and driver.sent.size()==1 and driver.sent[0][0]==50079)
	var packed = Codec.decode("c2_g_input_equip_and_materials",driver.sent.pop_front()[1])
	assert(packed[1][1]==64 and packed[3]=="B")
	receive(scene,[],goods)
	assert(form.code.visible and form.code.text=="PENDING")
	form.close.pressed.emit()
	goods[0][9] = 1
	receive(scene,[],goods)
	assert(not form.code.visible and not form.accepts(stale))
	assert(forge.submission.request.tag=="A" and forge.submission.view().placed[0].count==1)
	form.confirm()
	var submit = form.events.pop_front()
	await scene.act(submit)
	await scene.act(submit)
	assert(driver.sent.size()==1 and driver.sent[0][0]==50078)
	packed = Codec.decode("c2_g_input_items",driver.sent.pop_front()[1])
	assert(packed[1][0][1]==37 and packed[1][0][9]==1 and packed[2]=="A")
	receive(scene,[items],goods)
	forge.submission.put(37)
	receive(scene,[gear],goods)
	form.close.pressed.emit()
	receive(scene,[],[])
	assert(forge.submission.view().placed.is_empty() and form.visible)
	form.confirm()
	await scene.act(form.events.pop_front())
	assert(driver.sent.is_empty() and form.visible)
	receive(scene,[gift,gear],goods)
	forge.input_windows.clear()
	form.hide()
	receive(scene,[],goods)
	assert(not form.visible and forge.input_windows.stack.is_empty())
	var pin := {2:2,4:"",5:[],"pin":true}
	scene.view.present_prompt(pin)
	var box = scene.view.pin_box
	box.edit.text = "001"
	scene.view.present_prompt({1:2,2:2,4:"Question",5:[]})
	scene.view.present_prompt(pin)
	assert(box.edit.text=="001" and box.edit.secret and scene.view.message_box.visible)
	box.reply(false)
	assert(box.edit.text.is_empty() and not box.visible and scene.view.message_box.visible)
	scene.view.present_prompt(pin)
	box.edit.text = "001002"
	box.reply(true)
	assert(not box.visible and box.edit.text.is_empty() and box.events.size()==1)
	var events:Array = scene.view.drain()
	assert({"op":"second_password","value":"001002"} in events and box.events.is_empty())
	assert(scene.view.message_box.visible and not scene.view.message_box.edit.secret)
	assert(driver.sent.is_empty())
	scene.free()
	print("PASS input windows preserve tags, quantities, draft and independent lifetimes")
	quit()
