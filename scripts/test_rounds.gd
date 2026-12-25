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
	tap_at(Vector2(x,y)/1.5)

func tap_button(button:Button):
	tap_at(button.get_global_rect().get_center())

func tap_at(point:Vector2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)

const Rounds = preload("res://src/ui/rounds.gd")
const Packet = preload("res://src/infra/network/driver/rounds.gd")
const Flow = preload("res://src/flow/session_rules.gd")
var flow := Flow.new()

func sent(action:int,panel:Rounds,session:Session,driver:Transport):
	assert(panel.events.size()==1)
	var intent:Dictionary = panel.events.pop_front()
	assert(flow.decide(intent)=="rounds" and intent.action==action)
	session.perform(intent.op,intent)
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50095 and driver.sent.slice(11).get_string_from_utf8()==str(action))

func verify():
	var textures := {"items1":ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))}
	var path := OS.get_environment("ROUNDS_ART")
	var guide := "<color=red><u>Test</u></color>"
	if path:
		textures.rounds = ImageTexture.create_from_image(Image.load_from_file(path+"/rounds.webp"))
		guide = FileAccess.get_file_as_string(path+"/guide")
		assert(guide.count("\n")==2 and guide.contains("Tiền Du Long"))
	var items := {"106":{"Name":"Gift","IconBundleDir":"d","Icon":"i","Series":3},"42":{"Name":"Gear","IsEquip":true}}
	var icons := {"d/i":[1,0,0,16,16]}
	var session := Session.new()
	session.driver.free()
	var driver := Transport.new()
	session.driver = driver
	root.add_child(session)
	session.phase = "playing"
	flow.phase = "playing"
	driver.role_id = 9
	var panel := Rounds.new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	assert(Packet.decode("1:106_2:x:1".to_utf8_buffer()).is_empty())
	var offer := Packet.decode("1:106_2:8:1".to_utf8_buffer())
	panel.display(offer,items)
	assert(not panel.visible)
	var rows := []
	for i in 23:
		rows.append([106,i+1])
	panel.display({"step":0,"rows":rows},items,icons,textures)
	assert(panel.pool.size()==20 and panel.cells[19].entry.count==20)
	panel.display(Packet.decode("0:106_2|999_2|106_3|106_2|42_1".to_utf8_buffer()),items,icons,textures,{42:{"tier":2,"blocked":true}},guide)
	await process_frame
	assert(not panel.guide.get_parsed_text().contains("<u>") and panel.guide.get_parsed_text().length()>0)
	assert(panel.guide.get_content_height()<=panel.guide.size.y)
	assert(panel.cells.size()==20 and panel.pool.size()==4 and not panel.cells[4].entry)
	assert(panel.cells[3].entry.strong==100 and panel.cells[3].entry.blocked and panel.cells[3].tier==2)
	assert(panel.cells[0].icon and not panel.prize.entry and panel.coins.text=="0")
	tap(418,525)
	var inspect:Dictionary = panel.events.pop_front()
	assert(flow.decide(inspect)=="inspect_item" and inspect.row=={2:106,9:2,10:1,12:100,13:3})
	tap(1512,812)
	assert(panel.events.is_empty())
	tap(1292,812)
	sent(0,panel,session,driver)
	panel.display(Packet.decode("1:106_2:0:0".to_utf8_buffer()),items,icons,textures)
	assert(panel.cells[0].entry and panel.prize.entry and not panel.actions[2].disabled)
	tap(1512,812)
	assert(panel.events.is_empty() and panel.warning.contains("Không thể đổi"))
	panel.warning = ""
	panel.display(offer,items,icons,textures)
	assert(not panel.cells[0].entry and panel.cells[1].entry.count==3 and panel.cells[2].entry.count==2)
	assert(panel.coins.text=="8")
	tap(823,834)
	assert(panel.events.pop_front()==inspect)
	tap(1292,812)
	sent(1,panel,session,driver)
	tap(1512,812)
	sent(2,panel,session,driver)
	panel.display(Packet.decode("2".to_utf8_buffer()),items)
	assert(panel.prize.entry.count==2 and panel.coins.text=="0" and not panel.pending)
	tap(1292,908)
	sent(3,panel,session,driver)
	tap(1512,908)
	sent(4,panel,session,driver)
	tap(1069,908)
	assert(panel.confirm.dialog.visible and panel.events.is_empty())
	tap(1512,908)
	assert(panel.confirm.dialog.visible and panel.events.is_empty())
	tap_button(panel.confirm.dialog.cancel)
	assert(not panel.confirm.dialog.visible and panel.events.is_empty())
	tap(1069,908)
	panel.display(Packet.decode("2".to_utf8_buffer()),items)
	assert(not panel.confirm.dialog.visible)
	panel.leave()
	assert(panel.events.is_empty())
	tap(1069,908)
	tap_button(panel.confirm.dialog.accept)
	sent(-1,panel,session,driver)
	tap(1592,143)
	assert(not panel.visible and panel.events.is_empty())
	panel.display(Packet.decode("0:106_2".to_utf8_buffer()),items)
	assert(not panel.prize.entry and not panel.cells[1].entry)
	panel.display(Packet.decode("1:999_2:10:1".to_utf8_buffer()),items)
	assert(panel.cells[0].entry and not panel.pending and not panel.prize.entry)
	panel.choose(0)
	panel.choose(2)
	assert(panel.events.is_empty() and panel.warning==Rounds.NO_AWARD)
	panel.display(Packet.decode("-1".to_utf8_buffer()),items)
	assert(not panel.visible)
	panel.free()
	session.free()
	print("PASS rounds 50095, preview, pool, exchange guards, confirmations and close")
	quit()
