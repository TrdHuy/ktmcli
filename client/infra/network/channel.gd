extends RefCounted

# A bounded, length-prefixed UTF-8 envelope for the loopback demo.
const LIMIT := 65536
var pending := PackedByteArray()
var rejected := false

static func wrap(payload: Dictionary) -> PackedByteArray:
	var octets := JSON.stringify(payload).to_utf8_buffer()
	if octets.size() > LIMIT:
		return []
	var prefix := PackedByteArray()
	prefix.resize(4)
	prefix.encode_u32(0,octets.size())
	return prefix + octets

func consume(fragment: PackedByteArray) -> Array:
	if rejected:
		return []
	pending.append_array(fragment)
	var decoded := []
	while pending.size() >= 4:
		var width := pending.decode_u32(0)
		if width < 2 or width > LIMIT:
			rejected = true
			pending.clear()
			return []
		if pending.size() < 4+width:
			break
		var document = JSON.parse_string(pending.slice(4,4+width).get_string_from_utf8())
		if not document is Dictionary:
			rejected = true
			pending.clear()
			return []
		decoded.append(document)
		pending = pending.slice(4+width)
	return decoded
