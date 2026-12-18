extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")

# This correction is authoritative in the current scene. It is neither
# a path endpoint nor a request to load another region.
static func relocate(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,bots:Dictionary) -> Dictionary:
	var fields := payload.get_string_from_utf8().split(":")
	if fields.size()!=4:
		return {}
	for value in fields:
		if not value.is_valid_int() or int(value)<-2147483648 or int(value)>2147483647:
			return {}
	var id := int(fields[0])
	var unit:Dictionary = character if id==role else peers.get(id,bots.get(id,{}))
	if not unit or id<=0 or int(fields[1])<0 or int(fields[2])<0:
		return {}
	for index in 3:
		unit[13+index] = int(fields[index+1])
	var event := {"relocate":Vector2(unit[13],unit[14]),"direction":unit[15]}
	if id!=role:
		event.peer = id
	return event

# Legacy life refresh carries a position, but only updates resources.
# The separate revive message owns resurrection and placement.
static func refresh(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,monsters:Dictionary,live:Dictionary) -> Dictionary:
	var row = Proto.decode("sprite_relife_data",Proto.unwrap(payload),[1])
	if row==null or row[1]<=0:
		return {}
	if row[1]==role and character:
		for i in 3:
			character[16+2*i] = row[5+i]
	elif peers.has(row[1]):
		peers[row[1]][16] = row[5]
		return {"peer":row[1],"hp":row[5],"refresh":true}
	elif monsters.has(row[1]) and monster_health(monsters,live,row[1],row[5]):
		return {"monster":row[1]}
	return {}

static func monster_health(monsters:Dictionary,live:Dictionary,id:int,hp:int,limit:int=-1) -> bool:
	var row:Dictionary = monsters[id]
	if row[9]==hp and (limit<0 or row[10]==limit):
		return false
	# Network records are shared with queued and visible actors. Preserve
	# a fallen actor until a revive packet supplies its new placement.
	var shown:Dictionary = live.get(id,{})
	if shown and shown[9]<=0 and hp>0 and is_same(shown,row):
		live[id] = shown.duplicate()
	row[9] = hp
	if limit>=0:
		row[10] = limit
	return is_same(live.get(id),row)
