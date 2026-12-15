extends RefCounted

class Capture:
	var sent := []
	var original
	func send_text(command:int,body:String) -> bool:
		sent.append([command,body])
		return true
	func profile_request() -> String:
		return original.profile_request()

static func frame(code:int,payload:PackedByteArray) -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(6)
	packet.append_array(payload)
	packet.encode_u32(0,packet.size()-4)
	packet.encode_u16(4,code)
	return packet

static func run(transport,codec):
	var service = transport.new()
	var driver = service.driver
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,22:12,23:13,30:"17|0|0|0|0|0|0|0|0|0",56:{1:{2:1,3:0}}}
	driver.ingest(frame(50056,"15:18".to_utf8_buffer())+frame(50057,"1:3:9".to_utf8_buffer()))
	assert(driver.notices==["Tinh lực +3","Hoạt lực +5"] and driver.character[56][1]=={2:3,3:9})
	driver.ingest(frame(50056,"10:14".to_utf8_buffer())+frame(50057,"2:3:0".to_utf8_buffer()))
	assert(driver.notices.size()==2 and driver.character[22]==10 and driver.character[23]==14)
	assert(not driver.character[56].has(2))
	driver.peers[7] = {1:7,2:"Old"}
	driver.population.monsters[11] = {1:11,2:"Old"}
	for id in [7,11]:
		driver.ingest(frame(50068,codec.encode("g2_c_role_name_changed",{1:id,2:"New"})))
		driver.ingest(frame(50067,codec.encode("g2_c_role_title_changed",{1:id,2:"Title",3:"Guild"})))
	assert(driver.peers[7][2]=="New" and driver.peers[7][57]=="Title" and driver.peers[7][58]=="Guild")
	assert(driver.population.monsters[11][2]=="New" and driver.population.monsters[11][3]=="Title")
	driver.ingest(frame(50130,"7:18".to_utf8_buffer())+frame(50140,PackedByteArray()))
	assert(driver.peers[7][64]==18 and driver.prompts.pop_back().pin)
	var capture := Capture.new()
	capture.original = driver
	service.driver = capture
	service.perform("swap_set",{})
	assert(capture.sent.is_empty())
	service.phase = "playing"
	for command in ["profile","portrait","craft","swap_set","mount","title"]:
		service.perform(command,{"id":23})
	var input := {"value":"001002"}
	service.perform("second_password",input)
	assert(input.is_empty())
	assert(capture.sent==[[50001,"9:17"],[50055,"23"],[50058,"23"],[50077,""],[50046,""],[50130,"23"],[50140,"001002"]])
	driver.free()
	service.free()
	print("PASS role sender, gather and profession changes, peer and monster identity, PIN prompt")
