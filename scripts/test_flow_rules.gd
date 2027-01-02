extends SceneTree

# Luật của phiên: thao tác nào được phép ở phase nào, chữ của hộp thoại hệ thống, đăng nhập, đăng ký, tạo nhân vật, thiết lập.
# "-- --validation <file>" so luật form với bản C#, scripts/compare_reference.py gọi.
const Drivers = preload("parts/sign_in_drivers.gd")
const Preferences = preload("res://src/game/display.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var args := OS.get_cmdline_user_args()
	if args.size()==2 and args[0]=="--validation":
		await compare_validation(args[1])
		return
	check_phases()
	check_play_ops()
	check_access()
	await check_login()
	await check_creation()
	check_boxes()
	print("PASS session rules, dialogs, accounts, sign in, creation and settings")
	quit()

func check_phases():
	var flow = preload("res://src/flow/session_rules.gd").new()
	assert(flow.decide({"op":"select"})=="")
	assert(flow.decide({"op":"login"})=="login")
	flow.observe({"phase":"roster","role":1})
	assert(flow.decide({"op":"select"})=="select")
	assert(flow.decide({"op":"role_exit"})=="")
	for window in ["roster","creation"]:
		flow.observe({"phase":window})
		assert(flow.decide({"op":"role_back"})=="role_back")
		assert(flow.phase=="guest" and flow.decide({"op":"role_exit"})=="")

# Lúc đang chơi flow chặn các thao tác này, kèm lý do. Thao tác nào khác trong Intent.OPS cũng phải qua: bị chặn thì người chơi
# bấm mà không có gì xảy ra, như nút tự đánh ở KiemTheMobile#509.
const BLOCKED := {
	"login":"chỉ ở màn đăng nhập","access":"chỉ ở màn đăng nhập","login_saved":"chỉ ở màn đăng nhập","forget_account":"chỉ ở màn đăng nhập",
	"server":"chỉ ở màn chọn server","back_login":"chỉ ở màn chọn server",
	"new_role":"chỉ ở màn nhân vật","select":"chỉ ở màn nhân vật","create":"chỉ ở màn nhân vật","role_back":"chỉ ở màn nhân vật","role_exit":"chỉ ở màn nhân vật",
	"reconnect":"chỉ khi mất kết nối","exit_game":"chỉ khi mất kết nối, lỗi tài nguyên hoặc bản cũ; đang chơi thì dùng confirm_quit",
	"control_take":"chỉ khi xem bot","control_return":"chỉ khi xem bot",
}
# Contract đã có, phần chạy chưa làm. Cài xong mà chưa xóa khỏi đây thì bài hỏng.
const AWAITING := {"dojo":"KiemTheMobile#517"}

func check_play_ops():
	var Flow = preload("res://src/flow/module.gd")
	var Data = preload("res://libs/gamedata/src/module.gd")
	var ops:Dictionary = preload("res://src/ui/contract/intent.gd").OPS
	var stopped := []
	for op in ops:
		var flow = Flow.make()
		var setup = Flow.Setup.new()
		setup.origin = "http://127.0.0.1"
		flow.start(setup)
		var now = Data.Frame.new()
		now.phase = "playing"
		now.link.role = 1
		flow.observe(now,0)
		# Các trường flow có đọc; các trường khác không ảnh hưởng.
		if flow.judge(op,{"op":op,"accepted":true,"role":1,"serial":1,"user":"a"}).is_empty():
			stopped.append(op)
	var expected:Array = BLOCKED.keys()+AWAITING.keys()
	for op in stopped:
		assert(op in expected,"đang chơi mà flow bỏ rơi "+op)
	for op in expected:
		assert(op in ops and op in stopped,"flow cho qua, hoặc không còn trong Intent.OPS: "+op)

func check_boxes():
	preload("res://tests/control_buttons.gd").run(root,preload("res://src/ui/view.gd").new(),preload("res://src/flow/session_rules.gd").new())
	var local_box = preload("res://src/ui/client_dialog.gd").new()
	root.add_child(local_box)
	preload("res://tests/client_dialog.gd").check(local_box,preload("res://src/flow/client_dialog.gd"))
	local_box.free()
	preload("res://tests/stance_request.gd").check(root,preload("res://src/game/field.gd").new(),preload("res://src/infra/network/driver.gd").new(),preload("res://src/infra/network/proto.gd"),preload("res://src/game/stance.gd"),preload("res://src/infra/network/posture.gd"))
	preload("res://tests/system_settings.gd").run(root,preload("res://src/ui/settings.gd").new(),Preferences,preload("res://src/flow/session_rules.gd").new())
	var form = preload("res://src/ui/account/form.gd").new()
	root.add_child(form)
	form.display("guest",[])
	preload("res://tests/creation_skin.gd").check_validation(form,preload("res://src/flow/session_rules.gd").new(),preload("res://src/flow/client_dialog.gd"))
	form.free()

func check_login():
	await preload("res://tests/sign_in.gd").run(root,preload("res://src/infra/network/session.gd"),
		Drivers.SignInTransport,preload("res://src/flow/client_dialog.gd"))
	preload("res://tests/server_list.gd").run(root,preload("res://src/infra/network/session.gd"),
		Drivers.LoginDirectory,preload("res://src/ui/account/servers.gd"),preload("res://src/flow/client_dialog.gd"))
	preload("res://tests/play_refusal.gd").run(root,preload("res://src/infra/network/session.gd"),Drivers.SwitchSession,
		preload("res://src/flow/client_dialog.gd"),preload("res://src/infra/network/proto.gd"),
		preload("res://tests/server_switch.gd"),preload("res://tests/social_wire.gd"))
	await preload("res://tests/role_manager.gd").run(root,preload("res://src/infra/network/session.gd"),Drivers.CreationSession,
		preload("res://src/ui/account/form.gd"),preload("res://src/flow/session_rules.gd"),preload("res://src/infra/network/proto.gd"),
		preload("res://src/flow/client_dialog.gd"))
	var roles = preload("res://src/infra/network/session.gd").new()
	roles.driver.free()
	roles.driver = Drivers.CreationSession.new()
	root.add_child(roles)
	preload("res://tests/role_gate.gd").check(roles,preload("res://src/infra/network/proto.gd"),preload("res://src/flow/session_rules.gd").new())
	roles.free()

func check_access():
	var access = preload("res://src/flow/access.gd").new()
	var dialog = preload("res://src/ui/account/access.gd").new()
	root.add_child(dialog)
	dialog.layout(Vector2(1280,720))
	dialog.open("register")
	dialog.confirm()
	assert(dialog.events.pop_front().action=="register")
	var fields := {"user":"sample01","password":"example","repeat_password":"example","phone":"0123456789","email":"sample@example.org"}
	assert(access.step("recover",{"user":"sample","email":"a@b.co"}).has("error"))
	assert(not access.valid_secret("ABCDEFGH") and access.valid_secret("ABCDEFG!"))
	assert(not access.phone("123") and not access.email("sample@domain"))
	for action in ["register","recover"]:
		var challenge:Dictionary = access.step(action,fields)
		for i in 12:
			assert(challenge.marked.size()==3 and challenge.text.length()==6 and challenge.seconds==30)
			dialog.render(challenge)
			assert(dialog.glyphs.slots.get_child_count()==6)
			assert(access.step("local",{"answer":" "}).has("error"))
			dialog._process(30)
			assert(dialog.events.pop_front().action=="refresh")
			challenge = access.step("refresh",{})
		# Answer the last shown challenge: its marked letters in position order.
		var response := ""
		for i in 6:
			if i in challenge.marked:
				response += challenge.text[i]
		assert(response.length()==3)
		assert(access.step("local",{"answer":response}).submit==action)
		assert(access.step("local",{"answer":response}).is_empty())
		if action=="register":
			assert(access.complete({"code":0}).page=="done")
		else:
			dialog.render(access.complete({"code":200,"captcha":"sample".md5_text(),"expiry":60}))
			assert(dialog.seconds==60 and dialog.mode=="email")
			assert(access.step("email",{"answer":""}).has("error"))
			assert(access.step("email",{"answer":"wrong"}).has("error"))
			assert(access.step("email",{"answer":"sample"}).submit=="email")
			assert(access.complete({"code":200}).page=="replace")
			assert(access.step("replace",fields).has("error"))
			fields.password = "Example!"
			fields.repeat_password = fields.password
			assert(access.step("replace",fields).submit=="replace")
			assert(access.complete({"code":200}).page=="done")
	dialog.cancel()
	assert(dialog.entries.password.text.is_empty() and access.pending.is_empty())
	dialog.free()
	print("PASS account creation, local refresh, recovery codes and password rules")

func compare_validation(path:String):
	await check_creation()
	var formatted := preload("res://src/ui/rich_text.gd").new()
	const Rules = preload("res://src/flow/validation.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		for bits in 16:
			assert(Rules.accepts(row.text,bits&1!=0,bits&2!=0,bits&4!=0,bits&8!=0)==row.valid[bits],str(count))
		assert(Rules.number(row.text)==row.number,str(count))
		assert(Rules.email(row.text)==row.email,str(count))
		assert(preload("res://src/ui/text_input.gd").normalize(row.text)==row.normalized,str(count))
		assert(preload("res://src/infra/network/group_name.gd").has_word(row.text)==row.word,str(count))
		assert(formatted.plain("<i>"+row.text+"</i>")==row.plain,str(count))
		var settings:String = row.text+"|100|300|0|0|0|0|0|0|0|0|0|0|0|1"
		assert(preload("res://src/game/display.gd").load_values(settings,true)[0]==row.volume,str(count))
		for bits in 4:
			assert(Rules.standardize(row.text,bits&2!=0,bits&1!=0)==row.forms[bits],str(count))
		count += 1
	for value in ["ĐườngMôn","123456","123456789012"]:
		assert(Rules.name_error(value).is_empty())
	for value in ["","12345","1234567890123","Tên Lạ","12345!"]:
		assert(not Rules.name_error(value).is_empty())
	formatted.free()
	print("PASS form rules ",count)
	quit()

func check_creation():
	var driver = Drivers.CreationSession.new()
	var flow = preload("res://src/flow/session_rules.gd").new()
	var form = preload("res://src/ui/account/form.gd").new()
	var field = preload("res://src/game/field.gd").new()
	field.tables = {"maps":{"6":{"Name":"A"},"7":{"Name":"B"}}}
	root.add_child(form)
	root.add_child(field)
	driver.identity = "12:fixture"
	driver.replies[40000] = "999:6:7".to_utf8_buffer()
	assert(await driver.load_villages())
	assert(driver.requests[0]==[40000,"12:fixture"])
	var options:Array = field.village_options(driver.villages)
	assert(options.size()==2 and options[0].id==6)
	form.display("creation",[],options)
	flow.observe({"phase":"creation"})
	form.submit()
	assert(flow.decide(form.drain()[0])=="invalid" and not flow.issue.is_empty())
	form.nickname.text = "ĐườngMôn"
	form.sex.select(1)
	form.submit()
	var intent:Dictionary = form.drain()[0]
	assert(flow.decide(intent)=="create")
	driver.replies[102] = "-7:2345".to_utf8_buffer()
	assert(not await driver.create_role(intent))
	assert(driver.failure.contains("2s"))
	assert(driver.requests[1]==[102,"12:fixture:1:0:ĐườngMôn$:1:6"])
	driver.replies[102] = "1:10$0$0$First$5$0$|20$1$0$ĐườngMôn$1$0$".to_utf8_buffer()
	assert(await driver.create_role(intent) and driver.role_id==20)
	assert(driver.failure.is_empty())
	driver.drop()
	assert(driver.identity.is_empty() and driver.villages.is_empty())
	form.free()
	field.free()
	driver.free()
	print("PASS creation form, villages, local command 102 and newest role")
