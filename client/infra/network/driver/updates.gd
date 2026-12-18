extends RefCounted

const PORTRAIT := 50055
const STAMINA := 50056
const PROFESSION := 50057

static func apply(command:int,body:PackedByteArray,player:Dictionary,others:Dictionary,inspections=null) -> Array:
	if player.is_empty():
		return []
	if command in [138,170]:
		return funds(command,body,player)
	if command==141:
		return experience(body,player)
	if command==166:
		resources(body,player,others)
		return []
	if command not in [PORTRAIT,STAMINA,PROFESSION]:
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
			if inspections!=null:
				inspections.append([PORTRAIT,key,value])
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

static func experience(body:PackedByteArray,player:Dictionary) -> Array:
	var fields := body.get_string_from_utf8().split(":")
	if fields.size()<4:
		return []
	for i in 4:
		if not fields[i].strip_edges().is_valid_int():
			return []
	if fields[0].to_int()!=player[1]:
		return []
	var level := fields[1].to_int()
	var progress := fields[2].to_int()
	var reward := 0
	if fields.size()>4:
		if fields[4].strip_edges().is_valid_int():
			reward = fields[4].to_int()
	elif level==player[5]:
		reward = progress-player[9]
	player[5] = level
	player[9] = progress
	player[44] = fields[3].to_int()
	return ["Kinh nghiệm +%d"%reward] if reward>0 else []

static func resources(body:PackedByteArray,player:Dictionary,others:Dictionary):
	const Proto = preload("res://infra/network/driver/proto.gd")
	var values = Proto.decode("sprite_life_change_data",Proto.unwrap(body),[1])
	if values==null:
		return
	var id:int = values[1]
	if player[1]==id:
		for i in 3:
			player[16+2*i] = values[2+i]
			player[17+2*i] = values[5+i]
	elif others.has(id):
		others[id][16] = values[2]
		others[id][17] = values[5]

static func funds(command:int,body:PackedByteArray,player:Dictionary) -> Array:
	var fields := body.get_string_from_utf8().split(":")
	if fields.size()!=3:
		return []
	for value in fields:
		if not value.is_valid_int() or value.to_int() < -2147483648 or value.to_int()>2147483647:
			return []
	if int(fields[0])!=player[1]:
		return []
	var result := []
	for i in 2:
		var key:int = [7,41][i] if command==138 else [32,40][i]
		var amount := int(fields[i+1])
		if amount>player.get(key,0):
			result.append({"currency":[1,0][i] if command==138 else i+2,"amount":amount-player.get(key,0)})
		player[key] = amount
	return result
