extends RefCounted

const Abilities = preload("res://infra/network/driver/abilities.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")

var bridge:RefCounted
var codec:RefCounted

func _init():
	codec = KtmProtobufCodec.new()
	var types := {"batch":"*skill_result","skills":"int *skill_data"}
	var initial := {"batch":{1:[]},"skills":{1:0,2:null}}
	for name in ["skill_result","skill_data","g2_c_skill_cooldown","g2_c_sprite_buff"]:
		types[name] = Layouts.TYPES[name]
		initial[name] = Proto.initial(name)
	if codec.configure(types,initial):
		bridge = KtmCombat.new()

func decode(command:int,body:PackedByteArray) -> Array:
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
	return rows

# A hit can only write the local role or the single addressed entity.
# Compare against copies of these records, without copying an entire map.
static func selected(group:Dictionary,id:int) -> Dictionary:
	var copy := {}
	if group.has(id):
		copy[id] = group[id].duplicate(true)
	return copy

func hit(row:Dictionary,role:Dictionary,monsters:Dictionary,peers:Dictionary,bots:Dictionary) -> Dictionary:
	return bridge.hit(row,role,monsters,peers,bots)

func buff(body:PackedByteArray,leader:int,role:Dictionary,peers:Dictionary,bots:Dictionary,monsters:Dictionary,residents:Dictionary) -> Dictionary:
	var row = codec.decode_message("g2_c_sprite_buff",Proto.unwrap(body),[1,2])
	return {} if row==null else bridge.buff(row,leader,role,peers,bots,monsters,residents,Abilities.NPC_BASE)

func update(role:Dictionary,command:int,body:PackedByteArray) -> bool:
	return native_update(role,command,body)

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
