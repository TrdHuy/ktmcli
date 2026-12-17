extends RefCounted

# An in-game reconnect that the server refuses is answered by
# PlayZone_Network.cs, not by the pre-game handler: a dialog after which the
# game quits, a silent wait (-40) or a full reset (-60). A server switch still
# goes through the pre-game messages.
const Login = preload("res://tests/server_switch.gd")
const Dialog = preload("res://app/client_dialog.gd")

static func refuse(root,Session,Transport,reply,pending:=false) -> Node:
	var session = Session.new()
	session.driver.free()
	var driver = Transport.new()
	session.driver = driver
	root.add_child(session)
	Login.login(driver)
	driver.settings.cross_forwards = {Login.KEY:2222}
	driver.replies.erase(104)
	if reply!=null:
		driver.replies[104] = reply
	session.phase = "playing"
	if pending:
		driver.ingest(preload("res://tests/social_wire.gd").frame(14000,Login.transfer(driver)))
		assert(session.take_switch() and driver.route.pending)
	else:
		driver.interrupted()
		assert(session.snapshot().phase=="disconnected")
	await session.perform("reconnect",{})
	assert(driver.requests.map(func(item): return item[0])==[100,104])
	return session

static func run(root,Session,Transport):
	var Proto = preload("res://infra/network/driver/proto.gd")
	var fatal := {
		-10:"Tài khoản đã bị khóa vĩnh viễn do vi phạm quy định của trò chơi.",
		-70:"Tài khoản tạm thời bị khóa. Hãy liên lạc với BQT để được hỗ trợ.",
		-30:"Mật khẩu cấp 2 chưa được kiểm chứng.",
		-90:"Khởi tạo dữ liệu đăng nhập thất bại.",
	}
	for code in fatal:
		var session = await refuse(root,Session,Transport,Proto.encode("role_data",{1:code}))
		var snapshot:Dictionary = session.snapshot()
		assert(snapshot.phase=="resource_error" and snapshot.failure==fatal[code] and snapshot.failure_title=="Lỗi")
		var dialog := Dialog.session(snapshot.phase,snapshot.failure,snapshot.failure_title)
		assert(dialog.content==fatal[code] and dialog.title=="Lỗi" and dialog.ok=={"op":"exit_game"} and dialog.cancel==null)
		session.free()
	var missing = await refuse(root,Session,Transport,PackedByteArray([255]))
	assert(missing.snapshot().phase=="resource_error" and missing.driver.failure.begins_with("Không tìm thấy dữ liệu nhân vật"))
	missing.free()
	# -40 keeps the reconnect prompt; -60 clears the session like ReLoadGame(0).
	var waiting = await refuse(root,Session,Transport,Proto.encode("role_data",{1:-40}))
	assert(waiting.phase=="disconnected" and waiting.driver.failure.is_empty() and not waiting.driver.fatal)
	waiting.free()
	var reload = await refuse(root,Session,Transport,Proto.encode("role_data",{1:-60}))
	assert(reload.phase=="guest" and reload.driver.resume_state.is_empty() and reload.driver.failure.is_empty())
	reload.free()
	# No reply is a lost connection, not a refusal.
	var silent = await refuse(root,Session,Transport,null)
	assert(silent.phase=="disconnected" and silent.driver.failure.is_empty())
	silent.free()
	# A server switch keeps the pre-game handling.
	var switching = await refuse(root,Session,Transport,Proto.encode("role_data",{1:-10}),true)
	assert(switching.phase=="disconnected" and not switching.driver.fatal and switching.driver.gate.message=="Tài khoản đã bị khóa bởi Admin!")
	switching.free()
	print("PASS play refusal")
