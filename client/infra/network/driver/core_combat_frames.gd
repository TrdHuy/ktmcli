extends RefCounted

const Results = preload("res://infra/network/driver/results.gd")
const Abilities = preload("res://infra/network/driver/abilities.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")

var mode := str(ProjectSettings.get_setting("ktmcore/combat_frames","script"))
var bridge:RefCounted
var codec:RefCounted

func _init():
	if mode=="script":
		return
	if ClassDB.class_exists(&"KtmCombat") and ClassDB.class_exists(&"KtmProtobufCodec"):
		codec = ClassDB.instantiate(&"KtmProtobufCodec")
		var types := {"batch":"*skill_result","skills":"int *skill_data"}
		var initial := {"batch":{1:[]},"skills":{1:0,2:null}}
		for name in ["skill_result","skill_data","g2_c_skill_cooldown","g2_c_sprite_buff"]:
			types[name] = Layouts.TYPES[name]
			initial[name] = Proto.initial(name)
		if codec.configure(types,initial):
			bridge = ClassDB.instantiate(&"KtmCombat")
	if not bridge:
		push_error("KTM_COMBAT missing extension")

func decode(command:int,body:PackedByteArray) -> Array:
	if not bridge:
		return Results.decode(command,body)
	var data := Proto.unwrap(body)
	var rows := []
	if command==45014:
		var row = codec.decode_message("skill_result",data,[2,3])
		if row!=null:
			rows.append(row)
	elif command==45022:
		var batch = codec.decode_message("batch",data,[])
		if batch!=null:
			rows = batch[1]
	if mode=="native":
		return rows
	var original := Results.decode(command,body)
	if rows!=original:
		push_error("KTM_COMBAT mismatch results")
	return original

# A hit can only write the local role or the single addressed entity.
# Compare against copies of these records, without copying an entire map.
static func selected(group:Dictionary,id:int) -> Dictionary:
	var copy := {}
	if group.has(id):
		copy[id] = group[id].duplicate(true)
	return copy

func hit(row:Dictionary,role:Dictionary,monsters:Dictionary,peers:Dictionary,bots:Dictionary) -> Dictionary:
	if not bridge:
		return Results.apply(row,role,monsters,peers,bots)
	if mode=="native":
		return bridge.hit(row,role,monsters,peers,bots)
	var id:int = row[2]
	var actor := role.duplicate()
	var mobs := selected(monsters,id)
	var players := selected(peers,id)
	var actual:Dictionary = bridge.hit(row,actor,mobs,players,bots)
	var original := Results.apply(row,role,monsters,peers,bots)
	if actual!=original or actor!=role or mobs!=selected(monsters,id) or players!=selected(peers,id):
		push_error("KTM_COMBAT mismatch hp")
	return original

func buff(body:PackedByteArray,leader:int,role:Dictionary,peers:Dictionary,bots:Dictionary,monsters:Dictionary,residents:Dictionary) -> Dictionary:
	if not bridge:
		return Abilities.buff(body,leader,role,peers,bots,monsters,residents)
	var row = codec.decode_message("g2_c_sprite_buff",Proto.unwrap(body),[1,2])
	if mode=="native":
		return {} if row==null else bridge.buff(row,leader,role,peers,bots,monsters,residents,Abilities.NPC_BASE)
	var id:int = row[1] if row!=null else 0
	var actor := role.duplicate()
	if role.get(36) is Array:
		actor[36] = role[36].duplicate(true)
	var mobs := selected(monsters,id)
	var players := selected(peers,id)
	var actual:Dictionary = {} if row==null else bridge.buff(row,leader,actor,players,bots,mobs,residents,Abilities.NPC_BASE)
	var original := Abilities.buff(body,leader,role,peers,bots,monsters,residents)
	if actual!=original or actor!=role or mobs!=selected(monsters,id) or players!=selected(peers,id):
		push_error("KTM_COMBAT mismatch buff")
	return original

func update(role:Dictionary,command:int,body:PackedByteArray) -> bool:
	if not bridge:
		return Abilities.update(role,command,body)
	if mode=="native":
		return native_update(role,command,body)
	var actor := role.duplicate()
	if role.get(28) is Array:
		actor[28] = role[28].duplicate(true)
	var actual := native_update(actor,command,body)
	var original := Abilities.update(role,command,body)
	if actual!=original or role!=actor:
		push_error("KTM_COMBAT mismatch skill update")
	return original

func native_update(role:Dictionary,command:int,body:PackedByteArray) -> bool:
	if role.is_empty():
		return false
	match command:
		45000:
			var data = codec.decode_message("skills",Proto.unwrap(body),[])
			if data==null:
				return false
			role[49] = data[1]
			role[28] = data[2]
			return true
		45011:
			var row = codec.decode_message("g2_c_skill_cooldown",Proto.unwrap(body),[1])
			return row!=null and bridge.cooldown(role,row)
		45024:
			return bridge.reset(role,body.get_string_from_utf8())
	return false
