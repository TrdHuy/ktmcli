extends SceneTree

const Access = preload("res://src/flow/access.gd")
const Form = preload("res://src/ui/account/access.gd")
const Dialog = preload("res://src/ui/client_dialog.gd")

class Offline extends "res://src/infra/network/driver.gd":
	var down := false
	func configure() -> bool:
		return true
	func post(_path:String,_type:String,_body:PackedByteArray) -> Dictionary:
		sdk_unavailable = down
		return {}

class Waiting extends "res://src/infra/network/driver.gd":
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

class VillageReply extends Waiting:
	var body := "1:X"

	func login(_account:String,_password:String) -> bool:
		return await open_server({"uid":"7","account":"mock","mode":"0","timestamp":1,"ticket":"mock"})

	func request(command:int,data:String) -> PackedByteArray:
		if command==101:
			return "0:".to_utf8_buffer()
		if command==40000:
			return body.to_utf8_buffer()
		return await super.request(command,data)

	func check_role_connection() -> bool:
		return true

func check_villages():
	var session := preload("res://src/infra/network/session.gd").new()
	session.driver.free()
	var driver := VillageReply.new()
	session.driver = driver
	root.add_child(session)
	await session.perform("login",{"user":"mock","password":"mock"})
	assert(session.phase=="creation" and driver.villages.is_empty())
	var state := session.snapshot()
	var message := preload("res://src/flow/client_dialog.gd").session(state.phase,state.failure,state.failure_title)
	assert(message.title=="Lỗi" and message.content.contains("danh sách tân thủ thôn"))
	var popup := Dialog.new()
	root.add_child(popup)
	popup.present(message)
	popup.reply(true)
	assert(not popup.visible and not popup.events and session.phase=="creation")
	popup.free()
	for value in ["1:2147483648","-2147483649","1::2","1:x"]:
		driver.body = value
		session.phase = "roster"
		await session.perform("new_role",{})
		assert(session.phase=="creation" and driver.failure==message.content and not driver.villages)
	driver.body = "1: 7 :+8"
	session.phase = "roster"
	await session.perform("new_role",{})
	assert(session.phase=="creation" and not driver.failure and driver.villages==[1,7,8])
	driver.body = ""
	session.phase = "roster"
	await session.perform("new_role",{})
	assert(session.phase=="guest" and driver.failure==session.LOST)
	session.free()

class Cut extends VillageReply:
	var alive := true
	func check_role_connection() -> bool:
		return alive

# Máy chủ ngắt kết nối ở màn chọn hoặc tạo nhân vật: về màn trước và phải có câu báo, đọc xong đăng nhập lại thì hết.
func check_cut():
	for case in [["roster",true,false],["creation",true,false],["creation",false,false],["roster",true,true]]:
		var session := preload("res://src/infra/network/session.gd").new()
		session.driver.free()
		var driver := Cut.new()
		driver.body = "1:7"
		session.driver = driver
		root.add_child(session)
		await session.perform("login",{"user":"mock","password":"mock"})
		session.phase = case[0]
		# Đứng quá 15 phút mà máy chủ vẫn trả lời nhịp tim thì báo đứng lâu; nhịp tim không có trả lời thì báo mất kết nối.
		var now := Time.get_ticks_msec()
		driver.gate.start(now-driver.gate.STAY)
		if case[1]:
			driver.gate.received = now
		if case[2]:
			driver.verified_account = {"uid":"7"}
			driver.directory.groups = [{"title":"Cụm 1","rows":[]}]
		assert(session.snapshot().phase==case[0])
		driver.alive = false
		var state:Dictionary = session.snapshot()
		var message := preload("res://src/flow/client_dialog.gd").session(state.phase,state.failure,state.failure_title)
		assert(state.phase==("servers" if case[2] else "guest"))
		assert(message.title=="Thông báo" and message.content==(session.IDLE if case[1] else session.LOST))
		driver.alive = true
		driver.verified_account = {}
		session.phase = "guest"
		await session.perform("login",{"user":"mock","password":"mock"})
		assert(session.phase=="creation" and not driver.failure)
		session.free()

# Máy chủ trả lời lệnh 100 lần lượt theo replies, như khi phiên cũ của cùng tài khoản còn treo.
class Occupied extends Waiting:
	signal paused
	signal resume
	var replies := []

	func login(_account:String,_password:String) -> bool:
		return await open_server({"uid":"7","account":"mock","mode":"0","timestamp":1,"ticket":"mock"})

	func wait_redirect(_milliseconds:int):
		paused.emit.call_deferred()
		await resume

	func request(command:int,body:String) -> PackedByteArray:
		var reply := await super.request(command,body)
		return replies.pop_front().to_utf8_buffer() if command==100 else reply

# Rớt mạng rồi bấm Đăng nhập một lần là vào (KiemTheMobile#515).
func check_takeover():
	for case in ["accepted","refused","cancelled"]:
		var session := preload("res://src/infra/network/session.gd").new()
		session.driver.free()
		var driver := Occupied.new()
		driver.replies = ["-2","-2" if case=="refused" else "3"]
		session.driver = driver
		root.add_child(session)
		session.perform("login",{"user":"mock","password":"mock"})
		await driver.paused
		var state:Dictionary = session.snapshot()
		assert(state.phase=="authenticating" and not state.failure and driver.login_wait=="roster")
		if case=="cancelled":
			driver.drop()
		driver.resume.emit()
		while session.phase=="authenticating":
			await process_frame
		var sent:Array = driver.stages.map(func(step): return step[0])
		state = session.snapshot() if case!="accepted" else {"phase":session.phase,"failure":driver.failure}
		match case:
			"accepted":
				assert(sent==[20,100,20,100,101] and state.phase=="roster" and not state.failure)
			"refused":
				assert(sent==[20,100,20,100] and state.phase=="guest")
				assert(state.failure=="Tài khoản đang được dùng. Hãy thử lại sau ít phút.")
			"cancelled":
				assert(sent==[20,100] and state.phase=="guest" and not state.failure)
		session.free()

class History:
	func select(_id:int):
		pass

class Delayed extends Waiting:
	signal requested
	signal resume
	var wait_for := 101

	func login(_account:String,_password:String) -> bool:
		return await open_server({"uid":"7","account":"mock","mode":"0","timestamp":1,"ticket":"mock"})

	func request(command:int,body:String) -> PackedByteArray:
		if command==wait_for:
			requested.emit()
			await resume
			return ("1:9$0$0$Mock$5$0$" if command==101 else "1:invalid").to_utf8_buffer()
		if command==101:
			return "0:".to_utf8_buffer()
		return await super.request(command,body)

# Reach a submitted request the way the form does, so the core sees it too.
const VALID := {"user":"sampleuser012345","password":"Abcdefg!","repeat_password":"Abcdefg!","email":"qa@example.org",
	"phone":"0912345678"}

func answer(shown:Dictionary) -> String:
	var text := ""
	for i in 6:
		if i in shown.marked:
			text += shown.text[i]
	return text

func submit(access,mode:String):
	var shown:Dictionary = access.step(mode,VALID)
	assert(access.step("local",{"answer":answer(shown)}).submit==mode)

# Recovery up to the submitted e-mail code.
func submit_email(access):
	submit(access,"recover")
	assert(access.complete({"code":200,"message":null,"ticket":"t","expiry":60,"captcha":"sample".md5_text()}).page=="email")
	assert(access.step("email",{"answer":"sample"}).submit=="email")

func check_back(command:int,from_servers:bool):
	var session := preload("res://src/infra/network/session.gd").new()
	session.driver.free()
	var driver := Delayed.new()
	driver.wait_for = command
	session.driver = driver
	root.add_child(session)
	if from_servers:
		driver.history = History.new()
		var server := {2:1,5:"Host",7:4}
		assert(driver.directory.load_list(preload("res://src/infra/network/proto.gd").encode("buff_server_list_data_ex",
			{1:[server],2:[server],3:{2:1}})))
		driver.settings = {"forwards":{"1":1}}
		driver.verified_account = {"uid":"7","account":"mock","mode":"0","timestamp":1,"ticket":"mock"}
		session.phase = "servers"
		session.perform("server",{"id":1})
	else:
		session.perform("login",{"user":"mock","password":"mock"})
	await driver.requested
	assert(session.phase=="authenticating" and driver.login_wait=="role_list_sent")
	var flow := preload("res://src/flow/session_rules.gd").new()
	flow.observe({"phase":session.phase})
	for action in ["role_back","role_exit"]:
		assert(not flow.decide({"op":action}))
		flow.login_wait = driver.login_wait
		assert(not flow.decide({"op":"new_role"}))
		assert(flow.decide({"op":action})==action)
		flow.observe({"phase":session.phase})
	await session.perform("role_back",{})
	var expected := "servers" if from_servers else "guest"
	assert(session.phase==expected and not driver.role_id)
	driver.resume.emit()
	await process_frame
	assert(session.phase==expected and not driver.identity and not driver.roster and not driver.villages)
	assert(driver.verified_account.is_empty()!=from_servers)
	session.free()

func check_waiting():
	var scene := preload("test_advertise_item.gd").Scene.new()
	root.add_child(scene)
	var session = scene.link
	session.driver.free()
	var driver := Waiting.new()
	session.driver = driver
	session.add_child(driver)
	session.phase = "authenticating"
	assert(await driver.open_server({"uid":"7","account":"mock","mode":"0","timestamp":1,"ticket":"mock"}))
	assert(driver.stages==[[20,"server"],[100,"roster"],[101,"role_list_sent"]])
	var dialog = scene.view.client_dialog
	var form = scene.view.form.form
	scene.view.show_session({"phase":"authenticating","role":0,"enabled":true})
	assert(not form.await_roster({}) and form.login.visible)
	var store = preload("test_sprite_bundles.gd").LocalPack.new()
	var library = scene.infra.services.library
	library.packs.store = store
	library.packs.active = {"packs":{"intro":{"path":"fixture"}}}
	var image := ImageTexture.create_from_image(Image.create_empty(4,4,false,Image.FORMAT_RGBA8))
	var skins := {"scene":image,"enter":image,"exit":image,"back":image}
	assert(library.bundles.acquire("fixture",{"role_intro":skins}))
	for step in [["login","Đang kiểm tra"],["directory","Đang tải thông tin Server..."],["server","Đang kết nối tới Server..."],["roster","Đang tải danh sách nhân vật"]]:
		driver.login_wait = step[0]
		scene.wait_login()
		assert(dialog.visible and dialog.current.content.begins_with(step[1]))
		assert(not dialog.accept.visible and not dialog.cancel.visible)
		assert(form.frame.visible==(step[0]=="roster"))
		assert(form.login.visible==(step[0]=="login"))
	assert(not form.login.visible and not scene.view.hud.visible)
	assert(not form.picker.visible and not form.picker.intros and not form.picker.sheets)
	assert(form.frame.enter.visible and form.frame.scene.texture==image)
	assert(not form.frame.back.disabled and not form.frame.exit_game.disabled)
	driver.login_wait = "role_list_sent"
	scene.wait_login()
	assert(not dialog.visible and not dialog.events)
	assert(library.bundles.references("fixture")==2)
	form.frame.enter.pressed.emit()
	scene.view.drain()
	assert(dialog.current.content=="Xin hãy chọn một nhân vật." and not form.events)
	dialog.accept.pressed.emit()
	scene.view.show_session({"phase":"roster","role":0,"enabled":true,"choices":[{"name":"Test","level":2,"sex":0}]})
	assert(form.picker.visible and not form.frame.back.disabled and not form.frame.exit_game.disabled)
	library.release_roster()
	assert(library.bundles.references("fixture")==1)
	scene.free()

func _initialize():
	verify.call_deferred()

func verify():
	await check_waiting()
	await check_villages()
	await check_cut()
	await check_takeover()
	await check_back(101,true)
	await check_back(40000,false)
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
		submit(access,"register")
		reply = access.complete(await offline.account_request("register",request.fields))
		assert(reply.dialog.title=="Lỗi đăng ký")
		assert(reply.dialog.content.contains("kiểm tra lại mạng")==down)
	offline.free()
	submit(access,"register")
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
	submit_email(access)
	assert(access.complete({"code":200}).page=="replace")
	assert(access.step("replace",VALID).submit=="replace")
	reply = access.complete({"code":200})
	form.render(reply)
	assert(form.mode=="recover" and form.entries.email.visible and not form.entries.password.visible)
	assert(reply.dialog.content=="Cập nhật mật khẩu thành công!")
	submit_email(access)
	reply = access.complete({})
	assert(reply.dialog.title=="Lỗi kết nối" and reply.page=="recover")
	form.free()
	popup.free()
	print("PASS account notices and return tabs")
	quit()
