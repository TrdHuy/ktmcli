extends SceneTree

const Wire = preload("res://src/infra/network/driver/wire.gd")
const Session = preload("res://src/infra/network/session.gd")

class Transport extends "res://src/infra/network/driver/session.gd":
	var sent := PackedByteArray()
	func write_frame(packet:PackedByteArray) -> Error:
		sent = packet
		return OK

func _initialize():
	verify.call_deferred()

func tap(x:int,y:int):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)/1.5
		event.pressed = down
		root.push_input(event,true)

const PrayPanel = preload("res://src/ui/prayer.gd")
const Spin = preload("res://src/game/prayer.gd")
const Packet = preload("res://src/infra/network/driver/prayer.gd")

func sent(action:int,panel:PrayPanel,session:Session,driver:Transport):
	assert(panel.events.size()==1)
	var intent:Dictionary = panel.events.pop_front()
	assert(intent.op=="prayer" and intent.action==action)
	session.perform(intent.op,intent)
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50135 and driver.sent.slice(11).get_string_from_utf8()==str(action))

func verify():
	var textures := {"items1":ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))}
	var path := OS.get_environment("PRAYER_SHEET")
	if path:
		textures.prayer = ImageTexture.create_from_image(Image.load_from_file(path))
	var items := {"337":{"Name":"Gift","IconBundleDir":"d","Icon":"i","Series":3}}
	path = OS.get_environment("PRAYER_RECORDS")
	if path:
		var records:Array = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(not records.is_empty())
		for row in records:
			var result := Spin.describe({"key":row.Result},records,{},items)
			assert(result.awards.size()==row.Items.size() and result.word==row.PrayWord and result.thing==row.PrayThing)
		print("PASS %d prayer records"%records.size())
	var records := [{"Result":"1_2_0_0_0","PrayWord":"Word ".repeat(100),"PrayThing":"Go",
		"Buffs":[{"Key":1,"Value":2},{"Key":999,"Value":3}],"Items":[{"Key":337,"Value":2},{"Key":999,"Value":1}]}]
	var session := Session.new()
	session.driver.free()
	var driver := Transport.new()
	session.driver = driver
	root.add_child(session)
	session.phase = "playing"
	driver.role_id = 9
	var spin := Spin.new()
	var panel := PrayPanel.new()
	root.add_child(panel)
	panel.show()
	panel.layout(Vector2(1280,720))
	panel.launch.pressed.emit()
	sent(0,panel,session,driver)
	panel.launch.hide()
	var state := Packet.decode("0:1:0:1:1".to_utf8_buffer())
	spin.apply(state,20)
	panel.display(state,Spin.describe(state,records,{},items),textures)
	panel.point(spin.angle(),spin.selected)
	assert(panel.signs[0].visible and panel.history.get_parsed_text()=="Kim")
	await process_frame
	tap(1219,887)
	sent(1,panel,session,driver)
	state = Packet.decode("1:3:2:1_2_0_0_0:1:0:0".to_utf8_buffer())
	spin.apply(state,20)
	panel.lock()
	tap(1219,887)
	tap(1462,887)
	assert(panel.events.is_empty() and not panel.signs[0].visible)
	for i in 2400:
		spin.step(1.0/60)
		panel.point(spin.angle(),spin.selected)
		if not spin.rolling:
			break
	assert(not spin.rolling and panel.signs[1].visible and is_equal_approx(panel.arrow.rotation_degrees,92))
	var details := Spin.describe(state,records,{"1":{"Name":"Bonus"}},items,{"d/i":[1,0,0,16,16]})
	panel.display(state,details,textures)
	for i in 4:
		await process_frame
	assert(panel.content.size.y>panel.scroll.size.y and panel.thing.get_parsed_text()=="Go")
	assert(panel.history.get_parsed_text()=="Kim - Mộc" and panel.buffs.get_parsed_text()=="Bonus (Cấp 2)")
	assert(panel.awards.get_child_count()==1)
	panel.awards.get_child(0).pressed.emit()
	assert(panel.events.pop_front()=={"op":"inspect_item","row":{2:337,9:2,10:1,12:100,13:3}})
	tap(1462,887)
	sent(2,panel,session,driver)
	state = Packet.decode("2:0".to_utf8_buffer())
	spin.apply(state,20)
	panel.display(state,Spin.describe(state,records,{},items),textures)
	panel.point(spin.angle(),spin.selected)
	assert(panel.history.get_parsed_text()=="Chưa Chúc phúc" and panel.awards.get_child_count()==0)
	assert(panel.begin.disabled and panel.take.disabled and panel.arrow.rotation_degrees==0)
	tap(1556,142)
	assert(not panel.panel.visible)
	state = Packet.decode("0:1_2_0_0_0:1:0:0".to_utf8_buffer())
	spin.apply(state,25)
	panel.display(state,details,textures)
	panel.point(spin.angle(),spin.selected)
	assert(panel.panel.visible and spin.selected==-1 and spin.angle()==0)
	panel.free()
	session.free()
	print("PASS prayer wheel, actions, rewards, scroll, clear, reopen and 50135 packets")
	quit()
