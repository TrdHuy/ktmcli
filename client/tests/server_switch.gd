extends RefCounted

const HOST := "127.0.0.1"
const KEY := "127.0.0.1:8111"

static func transfer(driver,changes:Dictionary={}) -> PackedByteArray:
	var body := PackedByteArray()
	var fields := {1:PackedByteArray([8,1]),2:9,3:9000000001,4:7,5:4,6:25,7:3,8:HOST,9:8111}
	fields.merge(changes,true)
	for key in fields:
		driver.Proto.append_value(body,key,"bytes" if key==1 else ("text" if key==8 else "long"),fields[key])
	return body

static func login(driver):
	driver.active = true
	driver.uid = "2"
	driver.role_id = 9
	driver.server_id = 3
	driver.pulse.token = 18
	driver.settings = {"game_port":1111,"cross_forwards":{KEY:2222.0}}
	driver.resume_state = {"user":"fixture","ticket":"mock","adult":"0"}
	driver.replies[100] = "21".to_utf8_buffer()
	driver.replies[104] = driver.Proto.encode("role_data",{1:9,2:"Test",12:6,13:11,14:14})
	driver.replies[105] = "9:0".to_utf8_buffer()

static func run(root,Session,Transport,Wire):
	var session = Session.new()
	session.driver.free()
	var driver = Transport.new()
	session.driver = driver
	root.add_child(session)
	login(driver)
	session.phase = "playing"
	var frame:PackedByteArray = Wire.frame(14000,transfer(driver))
	var home:PackedByteArray = Wire.frame(14000,PackedByteArray([32,1]))
	driver.active = false
	driver.ingest(frame)
	assert(not session.take_switch())
	driver.active = true
	driver.ingest(home)
	assert(not session.take_switch())
	for bad in [{2:8},{3:0},{4:-1},{7:0},{9:8112},{9:65536},{8:"localhost"},{8:"127.0.0.1:4"},{8:HOST+" "},{8:"127.0.0.2"}]:
		driver.ingest(Wire.frame(14000,transfer(driver,bad)))
		assert(not session.take_switch())
	for bad in [null,{},[2222],{KEY:"2222"},{KEY:0},{KEY:-1},{KEY:65536},{KEY:100.2},{KEY:true}]:
		driver.settings.cross_forwards = bad
		driver.ingest(frame)
		assert(not session.take_switch())
	assert(driver.active and not driver.requests and not driver.ports)
	driver.settings.cross_forwards = {KEY:2222.0}
	driver.ingest(frame.slice(0,10))
	assert(not session.take_switch())
	driver.ingest(frame.slice(10)+home)
	assert(session.take_switch() and not session.take_switch())
	assert(session.phase=="disconnected" and driver.route.pending and not driver.active)
	await session.perform("reconnect",{})
	assert(session.phase=="loading_region" and driver.ports==[2222])
	assert(driver.requests.map(func(item): return item[0])==[100,104,105])
	var fields:PackedStringArray = driver.requests[0][1].split(":")
	assert(fields.size()==13 and fields[5]=="0" and fields[3]=="18" and fields[7]=="9")
	assert(fields[8]=="9000000001" and fields[9]=="7" and fields[10]=="3" and fields[11]==HOST and fields[12]=="8111")
	assert(driver.pulse.token==21 and driver.role_id==9 and driver.server_id==3)
	var visible := str(session.snapshot())
	assert(not visible.contains(KEY) and not visible.contains("mock"))
	driver.active = true
	session.phase = "playing"
	driver.ingest(Wire.frame(14000,PackedByteArray([16])))
	assert(not session.take_switch())
	driver.ingest(home)
	assert(session.take_switch())
	await session.perform("reconnect",{})
	assert(session.phase=="loading_region" and driver.ports==[2222,1111])
	assert(driver.requests[3][1].ends_with(":0:0:0:0::0") and driver.requests[3][1].split(":")[3]=="21")
	assert(not driver.route.target)
	driver.active = true
	session.phase = "playing"
	driver.ingest(frame)
	assert(session.take_switch())
	driver.redirect = true
	await session.perform("reconnect",{})
	assert(driver.pauses==[2500])
	assert(session.phase=="loading_region" and driver.ports==[2222,1111,2222,1111])
	assert(not driver.route.target and driver.requests[7][1].ends_with(":0:0:0:0::0"))
	driver.active = true
	session.phase = "playing"
	driver.ingest(frame)
	assert(session.take_switch())
	driver.settings.cross_forwards = {}
	await session.perform("reconnect",{})
	assert(session.phase=="disconnected" and driver.ports.size()==4)
	driver.settings.cross_forwards = {KEY:2222}
	await session.perform("reconnect",{})
	assert(session.phase=="loading_region" and driver.ports[-1]==2222)
	driver.active = true
	session.phase = "playing"
	driver.interrupted()
	assert(session.snapshot().phase=="disconnected" and not session.take_switch())
	await session.perform("reconnect",{})
	assert(session.phase=="loading_region" and driver.ports[-1]==2222)
	assert(driver.requests[-3][1].ends_with(KEY))
	driver.active = true
	session.phase = "playing"
	driver.ingest(Wire.frame(14000,PackedByteArray()))
	assert(session.take_switch())
	await session.perform("reconnect",{})
	assert(session.phase=="loading_region" and driver.ports[-1]==1111)
	driver.ingest(Wire.frame(106,"8")+frame,106)
	assert(not driver.route.pending)
	driver.ingest(Wire.frame(106,"9")+frame,106)
	assert(driver.route.pending)
	var before:int = driver.ports.size()
	session.phase = "playing"
	driver.active = true
	assert(session.take_switch())
	driver.redirect = true
	driver.cancel_transfer = true
	await session.perform("reconnect",{})
	assert(driver.pauses==[2500,2500] and driver.ports.size()==before+1)
	assert(session.phase=="guest")
	driver.drop()
	assert(not driver.route.target and not driver.resume_state and not driver.route.pending)
	session.free()
	print("PASS local server switch, role binding, allowlist, origin return, redirect and revoked route")
