extends RefCounted

var waiting := false
var cancel_exchange := []

# The target comes from a server notification. Unlike a world portal, there
# is no local gate id, no attempt id and no direction field in the reply.
func target(payload:PackedByteArray,role:int,character:Dictionary) -> Dictionary:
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
