extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Updates = preload("res://infra/network/driver/updates.gd")
static var character_core := KtmCharacter.new()

# This correction is authoritative in the current scene. It is neither
# a path endpoint nor a request to load another region.
# ktmcore/scene: relocation, life refresh and monster health are decided by
# ktmcore state/updates; the field writes are applied to the shared rows.
static func relocate(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,bots:Dictionary) -> Dictionary:
	var rows := [character,peers,bots]
	var result:Dictionary = character_core.relocate(payload.get_string_from_utf8(),rows[0],rows[1],rows[2])
	Updates.write(result.writes,rows[0],rows[1],rows[2])
	var event := {}
	if result.relocation!=null:
		event = {"relocate":Vector2(result.relocation[1],result.relocation[2]),"direction":result.relocation[3]}
		if result.relocation[0]!=role:
			event.peer = result.relocation[0]
	return event

# 183 names the unit that died. Monsters go through monster_health.
static func fall(payload:PackedByteArray,character:Dictionary,peers:Dictionary,bots:Dictionary) -> int:
	var text := payload.get_string_from_utf8()
	var rows := [character,peers,bots]
	var result:Dictionary = character_core.fall(text,rows[0],rows[1],rows[2])
	Updates.write(result.writes,rows[0],rows[1],rows[2])
	return result.id

# Legacy life refresh carries a position, but only updates resources.
# The separate revive message owns resurrection and placement.
static func refresh(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,monsters:Dictionary,live:Dictionary) -> Dictionary:
	var rows := [character,peers,monsters,live]
	var event := {}
	var row = Proto.decode("sprite_relife_data",Proto.unwrap(payload),[1])
	if row!=null and row[1]>0:
		var id:int = row[1]
		var result:Dictionary = character_core.refresh(row,rows[0],rows[1],rows[2],is_same(rows[3].get(id),rows[2].get(id)))
		if result.detach:
			rows[3][id] = rows[3][id].duplicate()
		Updates.write(result.writes,rows[0],rows[1],{},rows[2])
		match result.refresh:
			2: event = {"peer":id,"hp":row[5],"refresh":true}
			3: event = {"monster":id}
	return event

static func monster_health(monsters:Dictionary,live:Dictionary,id:int,hp:int,limit:int=-1) -> bool:
	var rows := [monsters,live]
	var result:Dictionary = character_core.health(rows[0],id,hp,limit,is_same(rows[1].get(id),rows[0].get(id)))
	if result.detach:
		rows[1][id] = rows[1][id].duplicate()
	Updates.write(result.writes,{},{},{},rows[0])
	return result.changed
