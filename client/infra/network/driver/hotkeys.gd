extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")
var pending := {}
# ktmcore/scene: upload timing and the aura toggle come from ktmcore.
var mirror := Core.create("scene",&"KtmHotkeys")

func clear():
	pending.clear()
	if mirror:
		mirror.clear()

func change(data:Dictionary,role:Dictionary,now:int):
	for key in ["keys","aura"]:
		if data.has(key):
			var field := 30 if key=="keys" else 31
			role[field] = data[key]
			pending[field] = now+1000
	if mirror:
		mirror.change(data.get("keys"),data.get("aura"),now)

func due(role:Dictionary,now:int) -> Array:
	if not mirror:
		return script_due(role,now)
	var decided:Array = mirror.due(role.get(30),role.get(31),now)
	if not Core.mode("scene")=="native":
		var original := script_due(role,now)
		Core.check("scene","hotkeys due",decided,original)
		return original
	for packet in decided:
		pending.erase(30 if packet[0]==45002 else 31)
	return decided

func script_due(role:Dictionary,now:int) -> Array:
	var packets := []
	for key in pending.keys():
		if now>=pending[key]:
			packets.append([45002 if key==30 else 45003,role[key]])
			pending.erase(key)
	return packets

func toggle(role:Dictionary) -> Array:
	if not mirror:
		return script_toggle(role)
	var decided:Array = mirror.toggle(role.get(31))
	if not Core.mode("scene")=="native":
		var original := script_toggle(role)
		Core.check("scene","hotkeys toggle",decided,original)
		return original
	if decided:
		role[31] = decided[1]
	return decided

func script_toggle(role:Dictionary) -> Array:
	var key = role.get(31)
	if not key is String:
		return []
	var parts := (key as String).split("_")
	if parts.size()!=2 or not parts[0].is_valid_int() or parts[0].to_int()<=0 or parts[1] not in ["0","1"]:
		return []
	role[31] = "%d_%d"%[parts[0].to_int(),int(parts[1]=="0")]
	return [45003,role[31]]
