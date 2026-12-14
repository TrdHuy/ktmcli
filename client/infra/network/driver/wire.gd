extends RefCounted

const MASK := 0x8c
const MAX_DECLARED := 131071
const MAX_OUT_BODY := 131060
var offset := 0
var buffer := PackedByteArray()
var failed := false

static func encode(command: int, text: String, ticks: int) -> PackedByteArray:
	return payload(command,text.to_utf8_buffer(),ticks)

static func payload(command:int,body:PackedByteArray,ticks:int,command_offset:=0) -> PackedByteArray:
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
