extends SceneTree

const PanelScript = preload("res://src/ui/resource_bonus.gd")
const Bonus = preload("res://src/ui/resource_bonus_state.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Wire = preload("res://src/infra/network/wire.gd")
const Session = preload("res://src/infra/network/session.gd")

class Transport extends "res://src/infra/network/driver.gd":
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

func verify():
	var panel := PanelScript.new()
	root.add_child(panel)
	preload("res://tests/resource_bonus.gd").check(panel)
	assert(Bonus.pretty_bytes(1152)=="1.12KB" and Bonus.pretty_bytes(1408)=="1.38KB")
	var rows := []
	for i in 7:
		rows.append({1:23,2:i+1})
	var packet := Codec.encode("bonus_download",{1:true,2:rows})
	var award = Codec.decode("bonus_download",packet)
	var files := [{"id":10,"name":"Map/10.zip","size":1152},{"id":11,"name":"Map/11.zip","size":2944}]
	var items := {"23":{"Name":"Token","IconBundleDir":"d","Icon":"i","Series":3}}
	var textures := {"items1":ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))}
	var path := OS.get_environment("RESOURCE_BONUS_SHEET")
	if path:
		textures.resource_bonus = ImageTexture.create_from_image(Image.load_from_file(path))
	panel.receive(award,files,items,{"d/i":[1,0,0,16,16]},textures)
	await process_frame
	await process_frame
	assert(panel.awards.get_child_count()==7 and panel.awards.size.x>panel.scroll.size.x)
	assert(panel.launch.text=="0%" and panel.info.get_parsed_text().contains("mỗi nhân vật"))
	assert(panel.warning.get_parsed_text().begins_with("Lưu ý:"))
	assert(panel.info.get_content_height()<=panel.info.size.y)
	assert(panel.warning.get_content_height()<=panel.warning.size.y)
	if path:
		panel.elapsed = 0
		panel._process(1.98)
		assert(panel.glow.region==Rect2(750,1518,150,150))
		panel._process(0.04)
		assert(panel.glow.region==Rect2(0,918,150,150))
	tap(907,655)
	assert(panel.events.size()==1 and panel.events.pop_front().row=={2:23,9:1,10:1,12:100,13:3})
	tap(1284,770)
	assert(not panel.box.visible and not panel.is_processing())
	var spot:Vector2 = panel.launch.get_global_rect().get_center()*1.5
	tap(roundi(spot.x),roundi(spot.y))
	assert(panel.box.visible)
	tap(1038,770)
	assert(panel.events.size()==1 and panel.claim.disabled)
	var first:Dictionary = panel.events.pop_front()
	panel.progress(first.token,74)
	assert(panel.bar.report.text=="74%" and panel.launch.text=="0%")
	panel.finish(first.token)
	assert(panel.summary.text=="Tổng số đã tải: 1/2 (1.12KB/4KB)" and panel.launch.text=="50%")
	var second:Dictionary = panel.events.pop_front()
	panel.finish(second.token)
	assert(panel.bar.value==100 and panel.launch.text=="100%" and not panel.claim.disabled)
	tap(1149,770)
	assert(panel.events.size()==1)
	var intent:Dictionary = panel.events.pop_front()
	assert(intent.op=="bonus_claim")
	var session := Session.new()
	session.driver.free()
	var driver := Transport.new()
	session.driver = driver
	root.add_child(session)
	session.phase = "playing"
	driver.role_id = 9
	session.perform(intent.op,intent)
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50071 and driver.sent.slice(11).get_string_from_utf8()=="9:2")
	panel.dismiss()
	assert(panel.awards.get_child_count()==0 and not panel.is_processing())
	panel.receive({1:true,2:[{1:7,2:1}]},[],{"7":{"Name":"Gear","IsEquip":true}},{},textures,{7:{"tier":2,"blocked":true}})
	var gear:Dictionary = panel.awards.get_child(0).entry
	assert(gear.strong==100 and gear.tier==2 and gear.blocked)
	panel.free()
	session.free()
	print("PASS resource bonus, preview, progress, retry, dismissal, rounding and claim packet")
	quit()
