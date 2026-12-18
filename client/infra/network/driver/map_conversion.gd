extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
var bridge := Core.create("protocol",&"KtmProtocol")
# The session clears this after the play confirmation or a failed send.
var waiting := false:
	set(value):
		waiting = value
		if bridge and not value:
			bridge.reset()
var cancel_exchange := []

# The target comes from a server notification. Unlike a world portal, there
# is no local gate id, no attempt id and no direction field in the reply.
func target(payload:PackedByteArray,role:int,character:Dictionary) -> Dictionary:
	if not bridge:
		return script_target(payload,role,character)
	var native:Dictionary = bridge.target(payload,role,not character.is_empty())
	if Core.mode("protocol")=="native":
		if native.is_empty():
			return {}
		waiting = true
		if native.restore:
			for current in [16,18,20]:
				character[current] = character.get(current+1,0)
		return {"key":-1,"map":native.map,"x":native.x,"y":native.y}
	var copy := character.duplicate()
	var expected := script_target(payload,role,character)
	var actual := {}
	if not native.is_empty():
		actual = {"key":-1,"map":native.map,"x":native.x,"y":native.y}
		if native.restore:
			for current in [16,18,20]:
				copy[current] = copy.get(current+1,0)
	Core.check("protocol","conversion target",[actual,copy,bridge.waiting()],[expected,character,waiting])
	return expected

func script_target(payload:PackedByteArray,role:int,character:Dictionary) -> Dictionary:
	if waiting or role<=0 or not character:
		return {}
	var fields := payload.get_string_from_utf8().split(":")
	if fields.size()!=6:
		return {}
	for value in fields:
		if not value.is_valid_int() or int(value)<-2147483648 or int(value)>2147483647:
			return {}
	if int(fields[0])!=role or int(fields[1])<=0 or int(fields[2])<0 or int(fields[3])<0:
		return {}
	waiting = true
	if int(fields[5])>0:
		for current in [16,18,20]:
			character[current] = character.get(current+1,0)
	return {"key":-1,"map":int(fields[1]),"x":int(fields[2]),"y":int(fields[3])}

# What one 123 reply means: malformed, not for this role (empty), another
# attempt is pending (rejection), refused (error) or the next scene.
static func reply(body:PackedByteArray,role:int) -> Dictionary:
	var raw := Proto.unwrap(body)
	return Core.route("protocol",&"KtmProtocol","map reply",func(core): return core.map_reply(raw,role),
		func(): return script_reply(raw,role))

static func script_reply(raw:PackedByteArray,role:int) -> Dictionary:
	var message = Proto.decode("scmap_change",raw,[1])
	if message==null:
		return {"malformed":true}
	if message[1]!=role:
		return {}
	match message[7]:
		5: return {"release":false,"rejection":[message[8],message[3]]}
		-1:
			if message[3]<=0 or message[4]<0 or message[5]<0:
				return {"release":true}
			return {"release":true,"scene":[message[3],message[4],message[5],message[6]]}
	return {"release":true,"error":message[7]}

func leave(role:int,trade,stalls,team):
	# Send the cancellation after play confirmation, before entering the map.
	cancel_exchange = trade.change({"action":4},role,0)
	if not cancel_exchange:
		trade.clear()
	stalls.clear()
	if team.id==-1:
		team.clear()
	else:
		team.dismiss()
		team.changed = true

func take_cancel() -> Array:
	var packet := cancel_exchange
	cancel_exchange = []
	return packet
