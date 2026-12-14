extends RefCounted

# Minimal protobuf support for SDK verification and the RoleSnapshot subset.
static func varint(n: int) -> PackedByteArray:
	var result := PackedByteArray()
	# Negative protobuf int64 values use ten bytes, without zigzag.
	if n < 0:
		for i in 9:
			result.append((n & 127) | 128)
			n >>= 7
		result.append(1)
		return result
	while n >= 128:
		result.append((n & 127) | 128)
		n >>= 7
	result.append(n)
	return result

static func text(number: int, value: String) -> PackedByteArray:
	var bytes := value.to_utf8_buffer()
	return varint((number << 3) | 2) + varint(bytes.size()) + bytes

static func verify(sid: String, timestamp: int, digest: String) -> PackedByteArray:
	var request := text(1, sid)
	if timestamp != 0:
		request.append_array(varint(16) + varint(timestamp))
	return request + text(3, digest)

var cursor := 0
var invalid := false

func read_number(data: PackedByteArray) -> int:
	var value := 0
	for shift in range(0,64,7):
		if cursor >= data.size():
			break
		var b := data[cursor]
		cursor += 1
		if shift == 63 and b > 1:
			break
		value |= (b & 127) << shift
		if b < 128:
			return value
	invalid = true
	return 0

func fields(data: PackedByteArray) -> Dictionary:
	if data.size()>2 and data[0]==0x78 and (data[0]*256+data[1])%31==0:
		data = data.decompress_dynamic(4194304,FileAccess.COMPRESSION_DEFLATE)
	var values := {}
	cursor = 0
	invalid = false
	while cursor < data.size():
		var tag := read_number(data)
		var number := tag >> 3
		if number <= 0 or invalid:
			return {}
		match tag & 7:
			0: values[number] = read_number(data)
			1: cursor += 8
			2:
				var length := read_number(data)
				if length < 0 or length > data.size()-cursor:
					return {}
				values[number] = data.slice(cursor,cursor+length)
				cursor += length
			5: cursor += 4
			_: return {}
		if invalid or cursor > data.size():
			return {}
	return values
