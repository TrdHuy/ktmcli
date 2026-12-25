extends RefCounted

var pending := {}
# ktmcore/scene: upload timing and the aura toggle come from ktmcore.
var mirror := KtmHotkeys.new()

func clear():
	pending.clear()
	mirror.clear()

func change(data:Dictionary,role:Dictionary,now:int):
	for key in ["keys","aura"]:
		if data.has(key):
			var field := 30 if key=="keys" else 31
			role[field] = data[key]
			pending[field] = now+1000
	mirror.change(data.get("keys"),data.get("aura"),now)

func due(role:Dictionary,now:int) -> Array:
	var decided:Array = mirror.due(role.get(30),role.get(31),now)
	for packet in decided:
		pending.erase(30 if packet[0]==45002 else 31)
	return decided

func toggle(role:Dictionary) -> Array:
	var decided:Array = mirror.toggle(role.get(31))
	if decided:
		role[31] = decided[1]
	return decided
