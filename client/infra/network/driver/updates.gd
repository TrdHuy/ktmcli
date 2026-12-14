extends RefCounted

const PORTRAIT := 50055
const STAMINA := 50056
const PROFESSION := 50057

static func apply(command:int,body:PackedByteArray,player:Dictionary,others:Dictionary) -> Array:
	if player.is_empty() or command not in [PORTRAIT,STAMINA,PROFESSION]:
		return []
	var fields := body.get_string_from_utf8().split(":")
	var needed := 3 if command==PROFESSION else 2
	if fields.size()<needed:
		return []
	var values:Array[int] = []
	for i in needed:
		var token := fields[i].strip_edges()
		if not token.is_valid_int():
			return []
		var number := token.to_int()
		if number < -2147483648 or number > 2147483647:
			return []
		values.append(number)
	var key := values[0]
	var value := values[1]
	var notices := []
	match command:
		PORTRAIT:
			if key==player[1]:
				player[24] = value
			elif others.has(key):
				others[key][24] = value
		STAMINA:
			if key>player[22]:
				notices.append("Tinh lực +%d"%int32_delta(key,player[22]))
			if value>player[23]:
				notices.append("Hoạt lực +%d"%int32_delta(value,player[23]))
			player[22] = key
			player[23] = value
		PROFESSION:
			if player[56]!=null and player[56].has(key):
				player[56][key][2] = value
				player[56][key][3] = values[2]
	return notices

static func int32_delta(current:int,previous:int) -> int:
	return ((current-previous+0x80000000)&0xffffffff)-0x80000000
