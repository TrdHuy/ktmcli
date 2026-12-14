extends RefCounted

const MASK := 0x8c
var buffer := PackedByteArray()
var failed := false

static func encode(command: int, text: String, ticks: int) -> PackedByteArray:
	return payload(command,text.to_utf8_buffer(),ticks)

static func payload(command:int,body:PackedByteArray,ticks:int) -> PackedByteArray:
	var packet := PackedByteArray()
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
	for i in packet.size():
		packet[i] ^= MASK
	return packet

# The server response uses a plain little-endian header without the client trailer.
func feed(chunk: PackedByteArray) -> Array:
	if failed:
		return []
	buffer.append_array(chunk)
	var result := []
	while buffer.size() >= 4:
		var length := buffer.decode_u32(0)
		if length < 2 or length > 1048576:
			failed = true
			buffer.clear()
			return []
		if buffer.size() < length + 4:
			break
		result.append([buffer.decode_u16(4), buffer.slice(6, length + 4)])
		buffer = buffer.slice(length + 4)
	return result
