extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Direct = preload("res://infra/network/driver/direct.gd")

static func add(role:Dictionary,event:Dictionary) -> Dictionary:
	if role.is_empty() or role[1]!=event[1] or event[2]<0 or event[7]!=0:
		return {}
	if role.get(27)==null:
		role[27] = []
	for existing in role[27]:
		if existing[1]==event[2]:
			return {}
	var until:String = event[9].replace("$",":") if event[9]!=null else ""
	var entry := {1:event[2],2:event[3],3:event[13],4:event[4],5:"1900-01-01 12:00:00",
		6:until,7:event[7],8:event[14],9:event[5],10:event[6],11:event[11],12:event[10],
		13:event[15],14:event[12]}
	role[27].append(entry)
	return {"row":entry,"item":entry[2],"amount":entry[9] if event[8]>0 else 0}

static func change(role:Dictionary,packet:PackedByteArray) -> Dictionary:
	var parsed = Direct.read("item_delta",packet,0,packet.size())
	if parsed==null:
		return {}
	# PlayZone_Network.cs announces these refusals whether or not the item is known.
	var refusal:int = {-1000:1,-3:2}.get(parsed.values[0],0)
	if refusal:
		return {"refusal":refusal}
	if parsed.values[0]<0 or role.get(27)==null:
		return {}
	var fields:PackedInt32Array = parsed.values
	for i in role[27].size():
		var entry:Dictionary = role[27][i]
		if entry[1]!=fields[2]:
			continue
		var slot:int = entry[3]
		var old:int = entry[9]
		if fields[5]>0:
			entry[3] = fields[3]
			entry[7] = fields[4]
			entry[9] = fields[5]
			entry[11] = fields[6]
		else:
			entry[9] = 0
			role[27].remove_at(i)
		var increase := 0
		var notice := ""
		match fields[1]:
			0,3,4,5:
				if fields[7]>0:
					increase = maxi(0,entry[9]-old)
			1:
				entry[10] = 1
				notice = "Trang bị thành công!"
			2:
				notice = "Gỡ trang bị thành công!"
		var event := {"row":entry,"item":entry[2],"amount":increase,"notice":notice}
		if fields[1] in [1,2]:
			event.body_slot = fields[3] if fields[1]==1 else slot
		return event
	return {}
