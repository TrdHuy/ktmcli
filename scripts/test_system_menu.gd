extends SceneTree

# Keep protocol checks local, including the save performed by the real UI.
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
		game.display = preload("res://src/game/display.gd").load_values("",true)

	func _process(_delta):
		pass

func _initialize():
	call_deferred("verify")

func tap(x:int,y:int):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = Vector2(x,y)/1.5
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	root.size = Vector2i(1280,720)
	var scene := Scene.new()
	root.add_child(scene)
	var textures := {}
	if OS.get_cmdline_user_args():
		var image := Image.load_from_file(OS.get_cmdline_user_args()[0])
		textures.system_menu = ImageTexture.create_from_image(image)
	var ui = scene.ui
	ui.open(textures)
	ui.startup.hide()
	ui.cover.hide()
	ui.show_session({"phase":"playing","role":9,"enabled":true,"name":"Sample"})
	ui.hud.hide()
	ui.layout(Vector2(1280,720))
	var menu = ui.settings
	var driver = scene.infra.connection.driver
	if textures:
		assert(menu.sheet==textures.system_menu and menu.sheet!=null)
	var action := {"op":"settings"}
	scene.handle(action)
	await process_frame
	await process_frame
	for child in menu.panel.get_children():
		if child is RichTextLabel:
			assert(child.get_content_height()<=child.size.y)
	for key in menu.OPTIONS:
		var box = menu.controls[key]
		assert(box.size.y<=70 and box.get_child(0).size.y<=70)
	menu.scroll.scroll_horizontal = 268
	await process_frame
	assert(menu.scroll.scroll_horizontal>255)
	tap(1112,559)
	assert(menu.controls[10].button_pressed and not menu.controls[11].button_pressed)
	menu.scroll.scroll_horizontal = 0
	await process_frame
	tap(892,266)
	assert(menu.controls[0].value>0 and menu.controls[0].value<1)
	tap(449,559)
	assert(menu.controls[3].button_pressed)
	tap(1590,157)
	assert(not menu.panel.visible and menu.events.is_empty() and not driver.frames)
	scene.handle(action)
	assert(not menu.controls[3].button_pressed and not menu.controls[10].button_pressed and menu.controls[0].value==1)
	tap(449,559)
	tap(1491,901)
	assert(menu.events.size()==1)
	scene.handle(menu.events.pop_front())
	assert(driver.frames.size()==1 and scene.game.display[3]==1)
	var packet:PackedByteArray = driver.frames.front()
	for index in packet.size():
		packet[index] ^= 0x8c
	assert(packet.decode_u16(4)==50014)
	var body := packet.slice(11)
	assert(body.get_string_from_utf8()=="100|100|300|1|0|0|0|0|0|0|0|0|0|0|1")
	assert(driver.character[53]==body.get_string_from_utf8())
	scene.handle(action)
	assert(menu.controls[3].button_pressed)
	tap(1644,406)
	assert(menu.events.size()==1)
	scene.handle(menu.events.pop_front())
	assert(ui.client_dialog.visible and ui.client_dialog.current.ok.op=="settings_quit")
	ui.client_dialog.reply(false)
	assert(menu.panel.visible and not ui.client_dialog.visible and not ui.client_dialog.events)
	assert(driver.frames.size()==1)
	menu.controls[2].value = 190
	scene.handle(action)
	assert(menu.controls[2].value==190 and driver.frames.size()==1)
	var loading := {"phase":"loading_region","role":9,"enabled":false}
	var ready := {"phase":"playing","role":9,"enabled":true,"name":"Sample"}
	ui.show_session(loading)
	assert(not menu.panel.visible)
	ui.show_session(ready)
	scene.handle(action)
	assert(menu.controls[2].value==300 and menu.controls[3].button_pressed)
	menu.finish(false)
	var auto = ui.auto_panel
	auto.open(driver.preferences.defaults())
	auto.select(1)
	auto.fields[0][2].button_pressed = false
	ui.show_session(loading)
	assert(not auto.is_visible_in_tree())
	ui.show_session(ready)
	assert(auto.panel.visible and auto.pages[1].visible and not auto.fields[0][2].button_pressed)
	ui.show_session({"phase":"lost","role":9,"enabled":false})
	assert(not auto.panel.visible and not auto.events and driver.frames.size()==1)
	scene.free()
	print("PASS settings reopen guards, cancel on map change and automatic settings across loading")
	print("PASS system menu click, cancel, save to 50014 and role, reopen, dismiss quit")
	quit()
