extends RefCounted

var pending := {}

func change(data:Dictionary,role:Dictionary,now:int):
	for key in ["keys","aura"]:
		if data.has(key):
			var field := 30 if key=="keys" else 31
			role[field] = data[key]
			pending[field] = now+1000

func due(role:Dictionary,now:int) -> Array:
	var packets := []
	for key in pending.keys():
		if now>=pending[key]:
			packets.append([45002 if key==30 else 45003,role[key]])
			pending.erase(key)
	return packets

func toggle(role:Dictionary) -> Array:
	var key = role.get(31)
	if not key is String:
		return []
	var parts := (key as String).split("_")
	if parts.size()!=2 or not parts[0].is_valid_int() or parts[0].to_int()<=0 or parts[1] not in ["0","1"]:
		return []
	role[31] = "%d_%d"%[parts[0].to_int(),int(parts[1]=="0")]
	return [45003,role[31]]
