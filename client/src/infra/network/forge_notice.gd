extends RefCounted

static func apply(character:Dictionary,body:PackedByteArray) -> bool:
	var fields := body.get_string_from_utf8().split(":")
	if fields.size()!=5 or not character.get(27) is Array:
		return false
	for value in fields:
		if not value.is_valid_int():
			return false
	if fields[1].to_int()!=character.get(1):
		return false
	var db := fields[2].to_int()
	for item in character[27]:
		if item[1]==db:
			item[4] = fields[3].to_int()
			item[10] = fields[4].to_int()
			return fields[0].to_int()>0
	return false
