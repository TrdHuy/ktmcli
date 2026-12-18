extends RefCounted

static var character_core := KtmCharacter.new()

const PORTRAIT := 50055
const STAMINA := 50056
const PROFESSION := 50057

# ktmcore/scene: every update is decided by ktmcore state/updates, which
# returns the field writes. Rows are shared with the scene, so they are
# written in place.
static func apply(command:int,body:PackedByteArray,player:Dictionary,others:Dictionary,inspections=null) -> Array:
	return core_apply(character_core,command,body,player,others,inspections)

# writes: [kind (0 role or player, 1 monster), id, path, value]
static func write(writes:Array,player:Dictionary,peers:Dictionary,bots:Dictionary={},monsters:Dictionary={}):
	for change in writes:
		var target = monsters.get(change[1])
		if change[0]==0:
			target = player if change[1]==player.get(1,0) and not player.is_empty() else peers.get(change[1],bots.get(change[1]))
		if target==null:
			continue
		var path:Array = change[2]
		for i in path.size()-1:
			target = target[path[i]]
		target[path.back()] = change[3]

static func core_apply(core:RefCounted,command:int,body:PackedByteArray,player:Dictionary,others:Dictionary,inspections) -> Array:
	if player.is_empty():
		return []
	if command==166:
		const Proto = preload("res://infra/network/driver/proto.gd")
		var values = Proto.decode("sprite_life_change_data",Proto.unwrap(body),[1])
		if values!=null:
			write(core.apply(166,values,player,others,{}).writes,player,others)
		return []
	if command not in [138,170,141,PORTRAIT,STAMINA,PROFESSION]:
		return []
	var result:Dictionary = core.text(command,body.get_string_from_utf8(),player,others,PackedInt64Array())
	write(result.writes,player,others)
	if result.portrait!=null and inspections!=null:
		inspections.append([PORTRAIT,result.portrait[0],result.portrait[1]])
	var notices := []
	for gain in result.gains:
		match gain[0]:
			4: notices.append("Tinh lực +%d"%gain[1])
			5: notices.append("Hoạt lực +%d"%gain[1])
			6: notices.append("Kinh nghiệm +%d"%gain[1])
			_: notices.append({"currency":gain[0],"amount":gain[1]})
	return notices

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
