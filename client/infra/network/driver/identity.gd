extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Updates = preload("res://infra/network/driver/updates.gd")
static var character_core := KtmCharacter.new()
var catalog := {}

# ktmcore/scene: school, ranks, repute, titles and names are decided by
# ktmcore state/updates, which returns the field writes for the shared rows.
func apply(command:int,body:PackedByteArray,role:Dictionary,peers:Dictionary,monsters:Dictionary):
	if not role.has(1):
		return
	return core_apply(character_core,command,body,role,peers,monsters)

func core_apply(core:RefCounted,command:int,body:PackedByteArray,role:Dictionary,peers:Dictionary,monsters:Dictionary):
	if command==50003:
		var change = Proto.decode("role_faction_changed",Proto.unwrap(body),[1])
		if not change:
			return false
		var result:Dictionary = core.apply(command,change,role,peers,monsters)
		Updates.write(result.writes,role,peers,{},monsters)
		return result.applied
	if command in [213,50070,50122,50133,50130,50131]:
		var titles := PackedInt64Array(catalog.keys().map(func(key): return int(key)))
		Updates.write(core.text(command,body.get_string_from_utf8(),role,peers,titles).writes,role,peers)
		return
	var row
	if command==50069:
		row = Proto.decode("repute_info",body)
	elif command in [50067,50068]:
		row = Proto.decode("g2_c_role_name_changed" if command==50068 else "g2_c_role_title_changed",body,[1])
	if row:
		Updates.write(core.apply(command,row,role,peers,monsters).writes,role,peers,{},monsters)
