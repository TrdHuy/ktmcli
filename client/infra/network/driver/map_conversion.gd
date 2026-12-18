extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
static var protocol_core := KtmProtocol.new()
var bridge := KtmProtocol.new()
# The session clears this after the play confirmation or a failed send.
var waiting := false:
	set(value):
		waiting = value
		if not value:
			bridge.reset()
var cancel_exchange := []

# The target comes from a server notification. Unlike a world portal, there
# is no local gate id, no attempt id and no direction field in the reply.
func target(payload:PackedByteArray,role:int,character:Dictionary) -> Dictionary:
	var native:Dictionary = bridge.target(payload,role,not character.is_empty())
	if native.is_empty():
		return {}
	waiting = true
	if native.restore:
		for current in [16,18,20]:
			character[current] = character.get(current+1,0)
	return {"key":-1,"map":native.map,"x":native.x,"y":native.y}

# What one 123 reply means: malformed, not for this role (empty), another
# attempt is pending (rejection), refused (error) or the next scene.
static func reply(body:PackedByteArray,role:int) -> Dictionary:
	var raw := Proto.unwrap(body)
	return protocol_core.map_reply(raw,role)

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
