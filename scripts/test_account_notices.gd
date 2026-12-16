extends SceneTree

const Access = preload("res://app/access.gd")
const Form = preload("res://ui/account/login/access.gd")
const Dialog = preload("res://ui/client_dialog.gd")

class Offline extends "res://infra/network/driver/session.gd":
	var down := false
	func configure() -> bool:
		return true
	func post(_path:String,_type:String,_body:PackedByteArray) -> Dictionary:
		sdk_unavailable = down
		return {}

class Waiting extends "res://infra/network/driver/session.gd":
	var stages := []

	func connect_qa() -> bool:
		return true

	func request(command:int,_body:String) -> PackedByteArray:
		stages.append([command,login_wait])
		match command:
			20:
				return "7:mock:mock:0".to_utf8_buffer()
			100:
				return "3".to_utf8_buffer()
			101:
				return "1:9$0$0$Mock$5$0$".to_utf8_buffer()
		assert(false)
		return PackedByteArray()

func check_waiting():
	var scene := preload("test_advertise_item.gd").Scene.new()
	root.add_child(scene)
	var session = scene.infra.connection
	session.driver.free()
	var driver := Waiting.new()
	session.driver = driver
	session.add_child(driver)
	session.phase = "authenticating"
	assert(await driver.open_server({"uid":"7","account":"mock","mode":"0","timestamp":1,"ticket":"mock"}))
	assert(driver.stages==[[20,"server"],[100,"roster"],[101,"role_list_sent"]])
	var dialog = scene.ui.client_dialog
	var form = scene.ui.form
	scene.ui.show_session({"phase":"authenticating","role":0,"enabled":true})
	assert(not form.await_roster({}) and form.login.visible)
	var store = preload("test_sprite_bundles.gd").LocalPack.new()
	scene.infra.content.store = store
	scene.infra.content.active = {"packs":{"intro":{"path":"fixture"}}}
	var image := ImageTexture.create_from_image(Image.create_empty(4,4,false,Image.FORMAT_RGBA8))
	var skins := {"scene":image,"enter":image,"exit":image,"back":image}
	assert(scene.infra.sprite_bundles.acquire("fixture",{"role_intro":skins}))
	for step in [["login","Đang kiểm tra"],["server","Đang kết nối tới Server..."],["roster","Đang tải danh sách nhân vật"]]:
		driver.login_wait = step[0]
		scene.show_login_wait(scene.infra.session().login_wait)
		assert(dialog.visible and dialog.current.content.begins_with(step[1]))
		assert(not dialog.accept.visible and not dialog.cancel.visible)
		assert(form.frame.visible==(step[0]=="roster"))
	assert(not form.login.visible and not scene.ui.hud.visible)
	assert(not form.picker.visible and not form.picker.intros and not form.picker.sheets)
	assert(form.frame.enter.visible and form.frame.scene.texture==image)
	assert(form.frame.back.disabled and form.frame.exit_game.disabled)
	driver.login_wait = "role_list_sent"
	scene.show_login_wait(scene.infra.session().login_wait)
	assert(not dialog.visible and not dialog.events)
	assert(scene.infra.sprite_bundles.references("fixture")==2)
	form.frame.enter.pressed.emit()
	scene.ui.drain()
	assert(dialog.current.content=="Xin hãy chọn một nhân vật." and not form.events)
	dialog.accept.pressed.emit()
	scene.ui.show_session({"phase":"roster","role":0,"enabled":true,"choices":[{"name":"Test","level":2,"sex":0}]})
	assert(form.picker.visible and not form.frame.back.disabled and not form.frame.exit_game.disabled)
	scene.infra.release_roster()
	assert(scene.infra.sprite_bundles.references("fixture")==1)
	scene.free()

func _initialize():
	verify.call_deferred()

func verify():
	await check_waiting()
	var form := Form.new()
	var popup := Dialog.new()
	root.add_child(form)
	root.add_child(popup)
	form.show()
	form.open("register")
	form.confirm()
	var access := Access.new()
	var request:Dictionary = form.events.pop_front()
	var reply := access.step(request.action,request.fields)
	form.render(reply)
	popup.present(reply.dialog)
	assert(popup.current.title=="Lỗi đăng ký" and popup.current.content=="Email không hợp lệ!")
	assert(form.feedback.text.is_empty() and form.mode=="register")
	popup.frame.accept.pressed.emit()
	assert(not popup.visible and form.modal.visible)
	var offline := Offline.new()
	root.add_child(offline)
	for down in [true,false]:
		offline.down = down
		access.intent = "register"
		reply = access.complete(await offline.account_request("register",request.fields))
		assert(reply.dialog.title=="Lỗi đăng ký")
		assert(reply.dialog.content.contains("kiểm tra lại mạng")==down)
	offline.free()
	access.intent = "register"
	reply = access.complete({"code":0})
	form.render(reply)
	assert(form.mode=="register" and form.links.visible and reply.dialog.title=="Đăng ký")
	form.open("recover")
	form.events.clear()
	form.confirm()
	request = form.events.pop_front()
	assert(request.fields.size()==2 and not request.fields.has("password"))
	assert(access.step("recover",request.fields).dialog.content=="Tên đăng nhập không hợp lệ!")
	form.render({"page":"replace"})
	assert(form.entries.password.visible and not form.entries.email.visible)
	access.intent = "replace"
	reply = access.complete({"code":200})
	form.render(reply)
	assert(form.mode=="recover" and form.entries.email.visible and not form.entries.password.visible)
	assert(reply.dialog.content=="Cập nhật mật khẩu thành công!")
	access.intent = "email"
	reply = access.complete({})
	assert(reply.dialog.title=="Lỗi kết nối" and reply.page=="recover")
	form.free()
	popup.free()
	print("PASS account notices and return tabs")
	quit()
