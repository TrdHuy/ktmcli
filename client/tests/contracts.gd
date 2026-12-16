extends RefCounted

static func equal(actual,expected) -> bool:
	if actual is PackedByteArray:
		return actual.hex_encode()==expected
	if actual is Dictionary:
		if not expected is Dictionary or actual.size()!=expected.size():
			return false
		for key in actual:
			if not expected.has(str(key)) or not equal(actual[key],expected[str(key)]):
				return false
		return true
	if actual is Array:
		if not expected is Array or actual.size()!=expected.size():
			return false
		for i in actual.size():
			if not equal(actual[i],expected[i]):
				return false
		return true
	if actual is int and expected is String and expected.is_valid_int():
		return actual==int(expected)
	return actual==expected
