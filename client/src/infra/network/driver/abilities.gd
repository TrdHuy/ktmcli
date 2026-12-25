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
				if value.strip_edges().is_valid_int():
					excluded[int(value)] = true
			for row in role[28]:
				if not excluded.has(row[2]):
					row[4] = 0
		_:
			return false
	return true

# BufferData is stored on the full role (tag 36) or monster (tag 14).
# The resource ID drives the visual, while the skill ID identifies the buff.
static func apply_buff(owner:Dictionary,tag:int,event:Dictionary,local:bool):
	if not owner.get(tag) is Array:
		owner[tag] = []
	var entries:Array = owner[tag]
	for i in range(entries.size()-1,-1,-1):
		if entries[i][1]==event[2]:
			entries.remove_at(i)
	if event[7]==1:
		entries.append({1:event[2],2:event[4],3:event[5],4:event[6],5:0,6:event[8] if local else null})

const NPC_BASE := 0x7f000000

static func buff(body:PackedByteArray,leader:int,role:Dictionary,peers:Dictionary,bots:Dictionary,monsters:Dictionary,residents:Dictionary) -> Dictionary:
	var event = Proto.decode("g2_c_sprite_buff",Proto.unwrap(body),[1,2])
	if event==null or event[7] not in [0,1] or not role:
		return {}
	var id:int = event[1]
	if id==leader:
		apply_buff(role,36,event,true)
	elif peers.has(id):
		apply_buff(peers[id],36,event,false)
	elif monsters.has(id):
		apply_buff(monsters[id],14,event,false)
	elif residents.has(id-NPC_BASE):
		# Scene IDs differ from the NPC directory keys. Keep this instance
		# until scene processing in case an ID is reused in the same batch.
		event.resident = residents[id-NPC_BASE]
	elif not bots.has(id):
		return {}
	return event
