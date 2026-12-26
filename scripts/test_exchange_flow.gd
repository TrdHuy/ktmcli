extends "test_map_actions.gd"

const Frames := preload("res://tests/social_wire.gd")
const Exchange := preload("res://src/game/exchange.gd")

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var driver = scene.link.driver
	driver.character = {1:7,7:500}
	driver.peers = {93:{2:"One"},99:{2:"Two"}}
	scene.field.capacity = 12
	scene.field.items = {"37":{"Name":"Food","Icon":"fruit","IconBundleDir":"bag","IsEquip":false}}
	await check_flow(scene,driver)
	scene.free()
	print("PASS exchange flow")
	quit()

func refresh(scene,driver):
	var trade:Dictionary = driver.trade.snapshot(7,driver.peers)
	assert(not trade.is_empty())
	scene.view.trade.display(Exchange.screen(scene.field,{"trade":trade,"money":500},scene.game.desk.item_context()))

func check_flow(scene,driver):
	var panel = scene.view.trade
	var trade = driver.trade
	# This is a real wire shape, independent of the encoder. The exchange
	# key is held by the server's index and omitted from the payload.
	var offer := "1007185d2a040807101e".hex_decode()
	driver.ingest(Frames.frame(173,offer))
	# No window is open, so the sheet is ignored.
	assert(trade.snapshot(7,driver.peers).is_empty())
	await scene.act({"op":"trade","action":1,"role":93})
	assert(driver.sent.pop_front()==[172,"7:93:1:-1".to_utf8_buffer()])
	driver.ingest(Frames.frame(172,"17:7:93:1")+Frames.frame(172,"17:93:7:3"))
	refresh(scene,driver)
	assert(panel.visible and not panel.state.valid)
	driver.ingest(Frames.frame(173,offer))
	var state:Dictionary = trade.snapshot(7,driver.peers)
	assert(state.offer==30)
	scene.view.trade.display(Exchange.screen(scene.field,{"trade":state,"money":500},scene.game.desk.item_context()))
	assert(panel.state.valid and panel.state.ticket==17)
	var item := {1:44,2:37,3:-1,4:0,7:0,9:1,10:0,11:0}
	scene.field.inventory.load_role([item])
	panel.set_inventory(Exchange.inventory(scene.field,{}))
	panel.inventory.get_child(0).pressed.emit()
	var add:Dictionary = panel.events.pop_front().actions[0].intent
	await scene.act(add)
	assert(driver.sent.pop_front()==[172,"7:93:5:44".to_utf8_buffer()])
	driver.ingest(Frames.frame(173,Codec.encode("exchange_data",{2:7,3:93,4:{7:[item]}})))
	refresh(scene,driver)
	assert(panel.state.mine.slots.size()==1)
	panel.offer.get_child(0).get_child(0).pressed.emit()
	await scene.act(panel.events.pop_front().actions[0].intent)
	assert(driver.sent.pop_front()==[172,"7:93:6:44".to_utf8_buffer()])
	# Removing the last item leaves a dictionary key with no entries.
	driver.ingest(Frames.frame(173,"1007185d2200".hex_decode()))
	assert(trade.snapshot(7,driver.peers).is_empty())
	driver.ingest(Frames.frame(173,"1007185d22020807".hex_decode()))
	refresh(scene,driver)
	assert(not panel.state.mine.slots)
	panel.change.pressed.emit()
	panel.dialog.edit.text = "37"
	panel.dialog.accept.pressed.emit()
	var old:Dictionary = panel.events.pop_front()
	await scene.act(old)
	assert(driver.sent.pop_front()==[172,"7:93:7:37".to_utf8_buffer()])
	for stale in [{1:18,2:7,3:93},{2:7,3:99},{2:93,3:99},{2:7,3:7}]:
		driver.ingest(Frames.frame(173,Codec.encode("exchange_data",stale)))
	for stale in ["18:7:99:1","18:99:7:3","18:99:7:4","18:93:7:4","1:99:7:11"]:
		driver.ingest(Frames.frame(172,stale))
	# Stale sheets and lines change nothing. The next order keeps ticket 17.
	assert(trade.snapshot(7,driver.peers).is_empty())
	panel.confirm.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[172,"7:93:9:17".to_utf8_buffer()])
	driver.ingest(Frames.frame(173,Codec.encode("exchange_data",{2:7,3:93,6:{7:1,93:1}})))
	refresh(scene,driver)
	panel.finish.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[172,"7:93:11:17".to_utf8_buffer()])
	driver.ingest(Frames.frame(172,"1:93:7:11"))
	refresh(scene,driver)
	assert(not panel.visible)
	driver.ingest(Frames.frame(172,"21:7:99:1")+Frames.frame(172,"21:99:7:3"))
	refresh(scene,driver)
	await scene.act(old)
	assert(not driver.sent)
	panel.cancel.pressed.emit()
	await scene.act(panel.events.pop_front())
	assert(driver.sent.pop_front()==[172,"7:99:4:21".to_utf8_buffer()])
	driver.ingest(Frames.frame(173,offer)+Frames.frame(172,"21:99:7:3"))
	# The canceled window stays closed: no sheet, no partner for new orders.
	assert(trade.snapshot(7,driver.peers)=={"open":false})
	assert(trade.request({"action":7,"amount":1},7,500).is_empty())
