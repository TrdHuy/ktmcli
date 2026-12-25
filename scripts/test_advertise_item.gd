extends SceneTree

# Keep protocol checks local, including the attached item in the chat packet.
class Capture extends "res://src/infra/network/driver/session.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

class Scene extends "res://app/main.gd":
	func _ready():
		infra.connection.driver.free()
		infra.connection.driver = Capture.new()
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		flow.phase = "playing"
		infra.connection.phase = "playing"

	func _process(_delta):
		pass

func _initialize():
	call_deferred("verify")

func tap(control:Control):
	var point := control.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	root.size = Vector2i(1280,720)
	var scene := Scene.new()
	root.add_child(scene)
	var ui = scene.ui
	var driver = scene.infra.connection.driver
	var textures := {}
	if OS.get_cmdline_user_args():
		var image := Image.load_from_file(OS.get_cmdline_user_args()[0])
		textures.advertise = ImageTexture.create_from_image(image)
	ui.open(textures)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Visitor"})
	ui.hud.hide()
	ui.layout(Vector2(1280,720))
	driver.role_id = 9
	driver.role_name = "Visitor"
	driver.character = {1:9}
	var row := {1:31,2:77,3:-1,7:1,9:4,11:0}
	driver.warehouse.rows = [row]
	var cell := {"source":row,"db":31,"id":77,"name":"Sample","count":4,"icon":[]}
	var data := {"open":true,"owner":9,"hand_label":"0","store_label":"0","can_move":true,
		"bag":{"capacity":6,"slots":{}},"store":{"capacity":6,"slots":{0:cell}}}
	var panel = ui.warehouse
	panel.display(data,textures,"Peer")
	ui.drain()
	await process_frame
	await process_frame
	tap(panel.grids[1].get_child(0))
	var inspect:Dictionary = ui.drain().pop_front()
	assert(inspect.row==row and inspect.actions[1].label=="Quảng bá")
	var card := {"name":"Sample","icon":"","color":Color.WHITE,"quality":"","units":0,"lines":[],"author":"","price":""}
	ui.item_details.display({"main":card,"other":{},"actions":inspect.actions},{},textures)
	await process_frame
	tap(ui.item_details.actions.get_child(1))
	var request:Dictionary = ui.drain().pop_front()
	assert(request.action=="share" and not ui.item_details.visible)
	scene.handle(request)
	await process_frame
	var ad = panel.advertisement
	assert(ad.visible and ad.preview.entry.source==row and ad.channel.item_count==5)
	assert(ad.frame.get_global_rect().get_center().is_equal_approx(Vector2(640,360)))
	if textures:
		assert(ad.sheet and ad.sheet==textures.advertise)
	tap(ad.ok)
	assert(ad.visible and ad.warning and not ui.drain() and not driver.frames)
	ad.channel.select(4)
	ad.content.text = "<b>Test</b>"
	# Opening an existing window rebinds the attachment only.
	scene.handle(request)
	assert(ad.channel.get_selected_id()==7 and ad.content.text=="<b>Test</b>")
	var other := cell.duplicate(true)
	other.source[1] = 33
	other.db = 33
	ad.present({"db":33},other,textures,"Peer")
	assert(ad.pending.db==33 and ad.preview.entry.source[1]==33)
	assert(ad.channel.item_count==5 and ad.channel.get_selected_id()==7 and ad.content.text=="<b>Test</b>")
	scene.handle(request)
	assert(ad.preview.entry.source[1]==31)
	tap(ad.ok)
	assert(not ad.visible and panel.visible)
	var post:Dictionary = ui.drain().pop_front()
	scene.handle(post)
	assert(driver.frames.size()==1 and driver.tips.front().contains("thành công"))
	var packet:PackedByteArray = driver.frames.front()
	for i in packet.size():
		packet[i] ^= 0x8c
	assert(packet.decode_u16(4)==159)
	var message = preload("res://src/infra/network/driver/proto.gd").decode("sprite_chat",packet.slice(11))
	assert(message[1]=="Visitor" and message[2]=="Peer" and message[3]=="Test" and message[4]==7)
	assert(message[5].size()==1 and message[5][0][1]==31 and message[5][0][9]==4)
	scene.handle(request)
	tap(ad.close)
	assert(not ad.visible and panel.visible and not ui.drain())
	scene.handle(request)
	cell.count = 3
	panel.display(data,textures,"")
	assert(not ad.visible and not ui.drain())
	row[9] = 3
	scene.handle(post)
	assert(driver.frames.size()==1)
	scene.free()
	print("PASS warehouse inspection, share dialog, one item in 159, cancel and stale quantity")
	quit()
