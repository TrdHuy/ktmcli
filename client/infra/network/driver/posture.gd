extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")

static func sit(point:Vector2,direction:int,now:int) -> PackedByteArray:
	return Proto.encode("c2_g_sprite_change_action",{1:direction,2:int(point.x),3:int(point.y),4:8,5:now})

static func read(command:int,body:PackedByteArray,leader:int,peers:Dictionary) -> Dictionary:
	var flying := command==45020
	var packet = Proto.decode("g2_c_fly_to_position" if flying else "g2_c_sprite_change_action",Proto.unwrap(body),[1])
	if packet==null or (packet[1]!=leader and not peers.has(packet[1])):
		return {}
	var event:Dictionary
	if flying:
		if not is_finite(packet[4]):
			return {}
		event = {"flight":true,"point":Vector2(packet[2],packet[3]),"direction":packet[5],"duration":packet[4]}
	else:
		if packet[5] not in [2,3,8]:
			return {}
		event = {"posture":packet[5],"point":Vector2(packet[3],packet[4]),"direction":packet[2]}
	if packet[1]!=leader:
		event.peer = packet[1]
	return event
