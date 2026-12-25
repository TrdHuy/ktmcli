extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")

# 428 replaces item properties only. Quantity and position come from bag updates.
static func apply(character:Dictionary,body:PackedByteArray) -> bool:
	if not character.get(27) is Array:
		return false
	var update = Proto.decode("goods_data",Proto.unwrap(body),[1])
	if update==null:
		return false
	for row in character[27]:
		if row[1]==update[1]:
			for index in [2,10,8,13,12,14]:
				row[index] = update[index]
			return true
	return false
