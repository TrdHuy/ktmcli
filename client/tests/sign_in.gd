extends RefCounted

static func request(session):
	await session.perform("login",{"user":"fixture","password":"mock"})

static func run(root,Session,Transport,Dialog):
	var session = Session.new()
	session.driver.free()
	var driver = Transport.new()
	session.driver = driver
	root.add_child(session)
	var proto = driver.Proto
	driver.payload = proto.encode("buff_server_list_data_ex",{2:[{2:7,5:"A",7:4}]})
	var identity := {1:"7".to_utf8_buffer(),2:"sdk".to_utf8_buffer(),3:1,4:"0".to_utf8_buffer(),5:"mock".to_utf8_buffer()}
	var rejected := {"-1":"Sai tài khoản","-2":"hết hạn","-10":"cấu trúc","-3:12":"12 giây","-3":"0 giây","-3:2147483648":"0 giây",
		"-3:\u00a0+15\u3000:ignored":"sau 15 giây","-3:\u001b28":"sau 0 giây",
		"-3:000000000000000000000030":"sau 30 giây","-3:999999999999999999999999":"sau 0 giây",
		"-4":"hỗ trợ","-999":"cấu trúc"}
	for error in rejected:
		driver.checks = identity.duplicate()
		driver.checks[1] = error.to_utf8_buffer()
		await request(session)
		assert(session.phase=="guest" and not driver.verified_account and not driver.fetch_count)
		assert(not driver.requests)
		var data:Dictionary = session.snapshot()
		assert(data.failure.contains(rejected[error]))
		assert(Dialog.session(data.phase,data.failure,data.failure_title).title=="Lỗi đăng nhập")
	driver.checks = {1:"-1".to_utf8_buffer()}
	await request(session)
	assert(driver.failure=="Sai tài khoản hoặc mật khẩu.")
	for missing in identity:
		driver.checks = identity.duplicate()
		driver.checks.erase(missing)
		await request(session)
		assert(session.phase=="guest" and not driver.fetch_count and not driver.verified_account)
	driver.checks = identity.duplicate()
	driver.checks[4] = "2".to_utf8_buffer()
	await request(session)
	assert(not driver.fetch_count and driver.failure.contains("cấu trúc"))
	for stage in ["LoginSDK.aspx","VerifyAccount.aspx"]:
		driver.unavailable = stage
		await request(session)
		assert(session.phase=="guest" and not driver.fetch_count)
		assert(Dialog.session(session.phase,driver.failure,driver.failure_title).title=="Lỗi kết nối")
	driver.unavailable = ""
	driver.response = {1:1,2:"Thông báo".to_utf8_buffer()}
	await request(session)
	assert(driver.failure=="Thông báo" and not driver.fetch_count)
	driver.response = {3:"mock".to_utf8_buffer()}
	driver.checks = identity
	await request(session)
	assert(session.phase=="servers" and driver.fetch_count==1 and driver.verified_account.mode=="0")
	var errors := {"-1:::":"không chính xác","-2:::":"đã cũ","-100:::":"hết hạn","-11005:::":"thất bại"}
	for reply in errors.keys()+["8:guest:mock:0","7:guest:mock:","7:guest:mock:5","7:guest::1","7:guest:mock",""]:
		driver.frame = reply
		driver.requests.clear()
		assert(not await driver.open_server(driver.verified_account))
		assert(driver.failure.contains(errors.get(reply,"gián đoạn")))
		assert(driver.requests==[20] and not driver.resume_state)
	driver.frame = "7:confirmed:mock:0"
	for code in ["-2","-11006","-100"]:
		driver.game_status = code
		driver.requests.clear()
		assert(not await driver.open_server(driver.verified_account))
		assert(driver.requests==([20,100,20,100] if code=="-2" else [20,100]) and not driver.resume_state)
		assert(driver.pauses==([2500] if code=="-2" else []))
		driver.pauses.clear()
		assert(driver.failure.contains({"-2":"đang được dùng","-11006":"Online","-100":"đầy"}[code]))
		await request(session)
	driver.game_status = "3"
	for adult in ["0","1"]:
		driver.frame = "7:confirmed:mock:"+adult
		driver.requests.clear()
		assert(await driver.open_server(driver.verified_account))
		assert(driver.requests==[20,100,101] and driver.identity=="7:confirmed")
		assert(driver.game_user=="confirmed" and driver.game_flag==adult)
		assert(driver.resume_state.adult==adult)
		driver.interrupted()
		driver.requests.clear()
		assert(await driver.resume_role())
		assert(driver.requests==[100,104,105] and driver.game_flag==adult and driver.game_user=="confirmed")
		# Tự nối lại khi đang chơi mà gặp -2 thì chỉ gửi một lần, chờ người chơi bấm.
		driver.interrupted()
		driver.requests.clear()
		driver.game_status = "-2"
		assert(not await driver.resume_role() and driver.requests==[100] and not driver.pauses)
		assert(driver.resume_state)
		driver.game_status = "3"
		driver.drop()
		assert(not driver.uid and not driver.resume_state)
		await request(session)
	session.free()
	print("PASS login transport, rejected identities, ticket errors and verified session flags")
