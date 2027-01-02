extends RefCounted

static func check(network,proto,flow):
	var driver = network.driver
	var gate = driver.gate
	gate.start(500)
	assert(gate.check(120499)=="")
	assert(gate.check(120500)=="ping")
	gate.acknowledge(120502)
	assert(gate.check(240500)=="ping" and gate.check(360500)=="close")
	# Mỗi nhịp đều có trả lời thì đứng bao lâu cũng không tự ngắt. Quá 15 phút mới báo đứng lâu.
	gate.start(0)
	for beat in range(1,8):
		var now:int = beat*gate.PERIOD
		assert(gate.check(now)=="ping" and gate.next_check==now+gate.PERIOD and not gate.overstayed(now))
		gate.acknowledge(now+50)
	assert(not gate.overstayed(899999) and gate.overstayed(900000))
	assert(gate.overstayed(960000) and not gate.overstayed(962000))
	gate.start(0)
	assert(gate.check(120999)=="ping")
	gate.start(0)
	assert(gate.check(121000)=="close")
	for status in [-1,-2,-10,-20,-50,-80,-30,-40,-60,-90]:
		driver.drop()
		gate = driver.gate
		gate.init_failed(proto.encode("role_data",{1:status,60:179}))
		match status:
			-1: assert(gate.message.contains("thiết bị"))
			-2: assert(gate.message.contains("đã đầy"))
			-10: assert(gate.message.contains("Admin"))
			-20,-50,-80: assert(gate.message.contains("2 phút"))
			-30,-60: assert(gate.message.is_empty() and not gate.waiting)
			-40: assert(gate.message.is_empty() and gate.waiting)
			_: assert(gate.message.contains("khởi tạo"))
	driver.drop()
	driver.gate.list_failed("-1:")
	assert(network.role_failure()=="guest")
	driver.gate.list_failed("-2:")
	assert(driver.gate.message.contains("đã đầy"))
	driver.drop()
	driver.verified_account = {"uid":"9"}
	driver.directory.groups = [{"id":1}]
	network.phase = "roster"
	driver.roster = [{"id":77}]
	driver.replies[104] = proto.encode("role_data",{1:-10})
	await network.perform("select",{"index":0})
	assert(network.phase=="role_error" and driver.gate.message.contains("Admin"))
	assert(driver.requests.size()==1 and driver.requests[0][0]==104)
	await network.perform("select",{"index":0})
	assert(driver.requests.size()==1)
	await network.perform("role_back",{})
	network.phase = "roster"
	driver.roster = [{"id":77}]
	driver.replies[104] = PackedByteArray([255])
	await network.perform("select",{"index":0})
	var snapshot:Dictionary = network.snapshot()
	assert(snapshot.phase=="role_error" and snapshot.role_title=="Lỗi" and snapshot.role_error.contains("khởi tạo"))
	flow.observe(snapshot)
	assert(flow.decide({"op":"role_back"})=="role_back")
	await network.perform("role_back",{})
	assert(network.phase=="servers" and driver.verified_account.uid=="9")
	assert(not driver.directory.groups.is_empty() and driver.gate.message.is_empty())
	for phase in ["creation","roster"]:
		network.phase = phase
		driver.gate.start(0)
		driver.role_id = 7
		driver.roster = [{"id":7}]
		driver.resume_state = {"role":7}
		assert(network.snapshot().phase=="servers")
		assert(driver.role_id==0 and driver.roster.is_empty() and driver.resume_state.is_empty())
	driver.drop()
	assert(driver.verified_account.is_empty() and driver.directory.groups.is_empty())
	print("PASS pregame status messages, timeout and closed socket")
