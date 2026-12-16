extends RefCounted

const MASK := 0x8c
const MAX_DECLARED := 131071
const MAX_OUT_BODY := 131060
var offset := 0
var buffer := PackedByteArray()
var failed := false

# The build selects one framing implementation. Comparison never owns a
# socket, delivers a second message or logs packet contents.
static var mode := str(ProjectSettings.get_setting("ktmcore/framing","script"))
static var writer:RefCounted
static var dispatcher:RefCounted
static var dispatch_marker := false
static var sent_marker := false
var reader:RefCounted
var read_marker := false

static func codec() -> RefCounted:
	if not ClassDB.class_exists(&"KtmFrameCodec"):
		push_error("KTM_FRAME missing extension")
		return null
	return ClassDB.instantiate(&"KtmFrameCodec") as RefCounted

static func encode(command: int, text: String, ticks: int) -> PackedByteArray:
	return payload(command,text.to_utf8_buffer(),ticks)

static func payload(command:int,body:PackedByteArray,ticks:int,command_offset:=0) -> PackedByteArray:
	if mode=="script":
		return script_payload(command,body,ticks,command_offset)
	if not writer:
		writer = codec()
		if not writer:
			return []
	var encoded:PackedByteArray = writer.encode(command,body,ticks & 0xffffffff,MASK,command_offset)
	if mode=="compare":
		var reference := script_payload(command,body,ticks,command_offset)
		if encoded!=reference:
			push_error("KTM_FRAME mismatch TX")
		encoded = reference
	if not sent_marker and not encoded.is_empty():
		sent_marker = true
		print("KTM_FRAME ",mode," TX")
	return encoded

static func script_payload(command:int,body:PackedByteArray,ticks:int,command_offset:int) -> PackedByteArray:
	var packet := PackedByteArray()
	if body.size()>MAX_OUT_BODY:
		return packet
	if command>100:
		command += command_offset
	packet.resize(11)
	packet.append_array(body)
	packet.encode_u32(0, packet.size() - 4)
	packet.encode_u16(4, command)
	packet.encode_u32(7, ticks)
	var crc := 0xffffffff
	for i in range(7, packet.size()):
		crc ^= packet[i]
		for bit in 8:
			crc = (crc >> 1) ^ (0xedb88320 if crc & 1 else 0)
	packet[6] = ((crc ^ 0xffffffff) % 255) ^ (command % 255)
	mask_range(packet,0,packet.size(),MASK)
	return packet

static func mask_range(data:PackedByteArray,start:int,count:int,key:int):
	for index in range(start,start+count):
		data[index] ^= key

# The server response uses a plain little-endian header without the client trailer.
func feed(chunk: PackedByteArray) -> Array:
	if failed:
		return []
	if mode=="script":
		return script_feed(chunk)
	if not reader:
		reader = codec()
		if not reader:
			failed = true
			return []
	var frames:Array = reader.feed(chunk,offset)
	if mode=="compare":
		var reference := script_feed(chunk)
		if frames!=reference or failed!=reader.failed():
			push_error("KTM_FRAME mismatch RX")
		frames = reference
	else:
		failed = reader.failed()
	if not read_marker and not frames.is_empty():
		read_marker = true
		print("KTM_FRAME ",mode," RX")
	return frames

func script_feed(chunk:PackedByteArray) -> Array:
	buffer.append_array(chunk)
	var result := []
	while buffer.size() >= 4:
		var length := buffer.decode_u32(0)
		if length < 2 or length > MAX_DECLARED:
			failed = true
			buffer.clear()
			return result
		if buffer.size() < length + 4:
			break
		var command := buffer.decode_u16(4)
		result.append([command-offset if command>100 else command,buffer.slice(6,length+4)])
		buffer = buffer.slice(length + 4)
	return result

# Half-open ranges of packet IDs that produce an inbound event. Verified
# against the desktop dispatcher for every u16 by test_dispatch_table.py.
const INBOUND := [
	1,2, 20,21, 22,24, 26,27, 98,109, 110,113, 114,115, 116,124, 125,133, 134,158, 159,182, 183,205,
	206,257, 258,266, 267,304, 305,308, 309,313, 315,352, 353,355, 356,382, 389,393, 394,405,
	406,407, 408,410, 411,435, 436,437, 439,440, 441,446, 447,450, 451,459, 460,471, 479,481,
	482,489, 497,509, 510,512, 514,525, 527,546, 547,626, 627,651, 652,654, 655,658, 660,677,
	678,686, 687,688, 700,713, 720,727, 730,734, 740,741, 750,753, 754,755, 760,765, 770,772,
	780,784, 791,792, 800,803, 810,812, 818,830, 831,834, 840,843, 850,852, 860,864, 870,873,
	880,885, 890,897, 900,903, 920,928, 930,936, 940,942, 944,947, 950,957, 968,970, 971,972,
	981,987, 991,998, 999,1005, 1010,1023, 1025,1027, 1030,1049, 1100,1109, 1120,1124, 1140,1142,
	1150,1163, 1180,1193, 1200,1202, 1300,1307, 1310,1313, 1315,1316, 1320,1325, 1330,1331,
	1340,1343, 1350,1355, 1356,1361, 1370,1382, 1390,1398, 1500,1503, 1510,1513, 1550,1561,
	1600,1608, 1610,1612, 1700,1705, 10206,10207, 11000,11001, 14000,14003, 14004,14005, 14006,14007,
	14010,14011, 30000,30001, 30100,30101, 32123,32124, 40000,40001, 45000,45001, 45002,45003,
	45009,45026, 50001,50004, 50005,50006, 50007,50011, 50012,50014, 50016,50028, 50030,50031,
	50032,50035, 50036,50038, 50039,50041, 50042,50052, 50053,50077, 50078,50079, 50081,50088,
	50089,50093, 50095,50096, 50099,50112, 50113,50119, 50120,50121, 50122,50125, 50130,50132,
	50133,50141, 50150,50151, 50153,50155, 50200,50201,
]

static func accepts(command:int,payload:PackedByteArray) -> bool:
	if mode=="script":
		return script_accepts(command,payload)
	if not dispatcher:
		dispatcher = codec()
		if not dispatcher or not dispatcher.configure_dispatch(PackedInt32Array(INBOUND)):
			push_error("KTM_FRAME missing dispatch")
			return false
	var accepted:bool = dispatcher.accepts(command,payload)
	if mode=="compare":
		var reference := script_accepts(command,payload)
		if reference!=accepted:
			push_error("KTM_FRAME mismatch dispatch")
		accepted = reference
	if accepted and not dispatch_marker:
		print("KTM_FRAME ",mode," dispatch")
		dispatch_marker = true
	return accepted

static func script_accepts(command:int,payload:PackedByteArray) -> bool:
	if command==1 or command==20:
		return payload.has(58)
	# The server also sends the equipment submission form (binary).
	return command==50079 or INBOUND.bsearch(command,false)%2==1


# Packet text is a field value, not a UTF-8 file. UTF8Encoding.GetString
# preserves an initial U+FEFF whereas Godot consumes it as a file marker.
static func text(body:PackedByteArray) -> String:
	var decoded := body.get_string_from_utf8()
	if body.size()>=3 and body[0]==0xef and body[1]==0xbb and body[2]==0xbf:
		return "\uFEFF"+decoded
	return decoded
