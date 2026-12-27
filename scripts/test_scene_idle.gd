extends SceneTree

const Codec = preload("res://src/infra/network/proto.gd")
const Session = preload("res://src/infra/network/session.gd")
const HERE := Vector2(705,311)

class Sink extends "res://src/infra/network/driver.gd":
	var clock := 63890000000000
	var captured := []
	var reject := -1
	var requests := []

	# Simulate a one-hour wall-clock correction after the driver started.
	func local_ms() -> int:
		return clock+3600000

	func protocol_ms() -> int:
		return clock

	func connect_qa() -> bool:
		return true

	func request(command:int,body:String) -> PackedByteArray:
		requests.append(command)
		match command:
			100:
				assert(body.get_slice(":",5)=="0")
				return "65".to_utf8_buffer()
			104: return Codec.encode("role_data",{1:9,2:"Fixture",12:6,13:705,14:311})
			105:
				assert(body=="9:%d"%(clock*10000))
				clock += 900
				return (body+":%d"%((clock-1500)*10000)).to_utf8_buffer()
			106: return "9".to_utf8_buffer()
			_: assert(false)
		return []

	func write_frame(packet:PackedByteArray) -> Error:
		var raw := packet.duplicate()
		preload("res://tests/social_wire.gd").mask_range(raw,0,raw.size(),Wire.MASK)
		assert(raw.decode_u32(0)==raw.size()-4)
		var command := raw.decode_u16(4)
		captured.append([command,raw.slice(11)])
		return ERR_CONNECTION_ERROR if command==reject else OK

	func records(command:int) -> Array:
		return captured.filter(func(row):return row[0]==command)

func _initialize():
	verify.call_deferred()

func verify():
	var driver := Sink.new()
	driver.role_id = 9
	driver.map_id = 6
	driver.active = true
	driver.timing.enter(0)
	driver.pulse.sign_in("55")
	driver.peers[73] = {}
	assert(driver.report_position(HERE,799) and driver.captured.is_empty())
	assert(driver.report_position(HERE,800))
	var position = Codec.decode("sprite_position_data",driver.records(112)[0][1],[1,2,3,4])
	assert(position[1]==9 and position[2]==6 and position[3]==705 and position[4]==311 and position[5]==[73])
	for tick in range(1,61):
		driver.clock += 2000
		var now := tick*2000
		assert(driver.report_position(HERE,now))
		assert(driver.report_position(HERE,now))
		assert(driver.heartbeat(now))
		assert(driver.records(613).size()==tick)
		assert(driver.records(613).back()[1].get_string_from_utf8()==("9:0:0" if tick==1 else "9:2000:2000"))
		driver.timing.received(613,now+12)
		if tick==31:
			# Transfer to another map keeps the same scene timer count.
			driver.transfer = true
			var sent := driver.captured.size()
			assert(driver.report_position(HERE,now+5000) and driver.heartbeat(now+5000))
			assert(driver.captured.size()==sent)
			driver.transfer = false
			driver.timing.enter(now)
		if tick<60:
			assert(driver.records(831).is_empty())
	assert(driver.records(23).size()==2)
	assert(driver.records(831).size()==1,"The 60th scene ping must send a one-way clock sample")
	assert(driver.records(831)[0][1].get_string_from_utf8()=="9:%d"%(driver.clock*10000))
	assert(driver.timing.ticks==0)
	# A delayed scene update runs once. It does not issue a burst of checks.
	driver.clock += 120000
	assert(driver.report_position(HERE,240000))
	assert(driver.records(831).size()==1 and driver.timing.ticks==1)
	root.add_child(driver)
	var started := Time.get_ticks_msec()
	await driver.wait_redirect(2500)
	assert(Time.get_ticks_msec()-started>=2500)
	driver.free()
	check_silence()
	check_lost_ping()
	check_reply()
	await check_resume()
	print("PASS scene idle and map transfer, clock samples, timeout, interruption and offline reconnect")
	quit()

func check_silence():
	var timer := preload("res://src/infra/network/timing.gd").new()
	timer.enter(0)
	for tick in range(1,61):
		var packet := timer.sample(9,tick*2000,tick*2000)
		assert(packet.is_empty()==(tick!=1))
		assert(timer.expired(false)==(tick>10))
		assert(not timer.expired(true))
	assert(timer.clock_request(9,150000)=="9:1500000000")
	assert(timer.clock_request(9,150000).is_empty())
	timer.received(112,121000)
	assert(not timer.expired(false) and timer.started.has(613))

static func frame(command:int,body:PackedByteArray) -> PackedByteArray:
	var header := PackedByteArray()
	header.resize(6)
	header.encode_u32(0,body.size()+2)
	header.encode_u16(4,command)
	return header+body

# Trả lời của gói đo ping tới lúc đang chuyển bản đồ thì bị bỏ qua (KiemTheMobile#349). Vào bản đồ mới phải đo lại được.
func check_lost_ping():
	var answer := frame(613,"1".to_utf8_buffer())
	var change := frame(123,Codec.encode("scmap_change",{1:9,2:1,3:7,4:705,5:311,6:0,7:-1}))
	for arrival in ["cùng lượt nhận với gói đổi bản đồ","lúc đang tải","sau khi đã vào bản đồ","không bao giờ"]:
		var driver := Sink.new()
		driver.role_id = 9
		driver.map_id = 6
		driver.active = true
		var start := Time.get_ticks_msec()-20000
		driver.timing.enter(start-2000)
		driver.timing.displayed = 15
		assert(driver.report_position(HERE,start) and driver.records(613).size()==1)
		driver.ingest(change+(answer if arrival.begins_with("cùng") else PackedByteArray()))
		assert(driver.transfer and not driver.active and driver.map_id==7,"gói đổi bản đồ")
		if arrival=="lúc đang tải":
			driver.ingest(answer)
		driver.transfer = false
		driver.active = true
		var entered := start+15000
		driver.timing.enter(entered)
		if arrival.begins_with("sau"):
			driver.ingest(answer)
		assert(driver.timing.label(entered)==15,"giữ số cũ tới khi đo lại: "+arrival)
		assert(driver.report_position(HERE,entered+2000) and driver.records(613).size()==2,"phải đo lại: "+arrival)
		driver.timing.received(613,entered+2030)
		assert(driver.timing.label(entered+2030)==30,"ping sau khi đo lại: "+arrival)
		# Mất mạng thật giữa lúc chơi thì vẫn báo, và không gửi chồng gói đo.
		for tick in range(2,8):
			assert(driver.report_position(HERE,entered+tick*2000))
		assert(driver.records(613).size()==3 and driver.timing.label(entered+13999)==30 and driver.timing.label(entered+14000)==9999)
		driver.free()

func check_reply():
	var driver := Sink.new()
	driver.active = true
	driver.role_id = 9
	driver.pulse.delta = 77
	driver.clock = 10000
	for body in ["5:98000000:95000000","9:94000000:1","9:98000000:1:2000000","9:abc:1","9:1"]:
		driver.timing.clock_reply(9,body.to_utf8_buffer(),100000000)
		assert(driver.timing.local_minus_server==0)
	var reply := "9:98000000:95000000".to_utf8_buffer()
	var header := PackedByteArray()
	header.resize(6)
	header.encode_u32(0,reply.size()+2)
	header.encode_u16(4,831)
	driver.ingest(header+reply)
	assert(driver.timing.local_minus_server==4000000 and driver.pulse.delta==77)
	for bad in ["5:98000000:95000000","9","9:abc:1","9:1:abc"]:
		driver.timing.sync_reply(9,bad,100000000)
		assert(driver.timing.local_minus_server==4000000)
	header.encode_u16(4,832)
	driver.ingest(header+reply)
	assert(driver.timing.local_minus_server==5000000 and driver.pulse.delta==77)
	driver.free()

func check_resume():
	var session := Session.new()
	session.driver.free()
	var driver := Sink.new()
	session.driver = driver
	session.phase = "playing"
	driver.role_id = 9
	driver.active = true
	driver.pulse.sign_in("41")
	driver.resume_state = {"ticket":"synthetic","user":"example","adult":"0"}
	driver.timing.enter(-2000)
	driver.timing.ticks = 59
	driver.reject = 831
	await session.perform("location",{"point":HERE})
	assert(session.phase=="disconnected" and not driver.active and driver.resume_state.token==41)
	assert(not driver.timing.started and driver.timing.ticks==0 and not driver.timing.deadlines)
	driver.captured.clear()
	assert(driver.report_position(HERE,30000) and driver.heartbeat(30000))
	assert(driver.captured.is_empty())
	driver.reject = -1
	await session.perform("reconnect",{})
	assert(session.phase=="loading_region" and driver.requests==[100,104,105])
	assert(driver.timing.local_minus_server==10500000)
	await session.finish_region(true)
	assert(session.phase=="playing" and driver.active and driver.pulse.token==65)
	assert(driver.requests==[100,104,105,106] and not driver.records(831))
	assert(driver.report_position(HERE,driver.timing.deadlines[613]))
	assert(driver.records(613)[0][1].get_string_from_utf8()=="9:0:0")
	assert(driver.heartbeat(driver.timing.deadlines[23]))
	var beat = Codec.decode("scclient_heart",driver.records(23)[0][1],[1,2,4])
	assert(beat[1]==9 and beat[2]==65)
	driver.free()
	session.free()
