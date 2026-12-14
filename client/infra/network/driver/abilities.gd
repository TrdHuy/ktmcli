extends RefCounted
const Proto = preload("res://infra/network/driver/proto.gd")

static func update(role:Dictionary,command:int,body:PackedByteArray) -> bool:
	if role.is_empty():
		return false
	match command:
		45000:
			var list = Proto.parse(PackedStringArray(["int","*skill_data"]),{1:0,2:null},Proto.unwrap(body))
			if list==null:
				return false
			role[49] = list[1]
			role[28] = list[2]
		45011:
			var change = Proto.decode("g2_c_skill_cooldown",Proto.unwrap(body),[1])
			if change==null or role.get(28)==null:
				return false
			for row in role[28]:
				if row[2]==change[1]:
					row[4] = change[2]
					row[5] = change[3]
					return true
			return false
		45024:
			if role.get(28)==null:
				return false
			var excluded := {}
			for value in body.get_string_from_utf8().split(":"):
				if value.is_valid_int():
					excluded[int(value)] = true
			for row in role[28]:
				if not excluded.has(row[2]):
					row[4] = 0
		_:
			return false
	return true
