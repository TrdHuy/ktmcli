extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")

static func sit(point:Vector2,direction:int,now:int) -> PackedByteArray:
	return Proto.encode("c2_g_sprite_change_action",{1:direction,2:int(point.x),3:int(point.y),4:8,5:now})

static func read(command:int,body:PackedByteArray,leader:int,peers:Dictionary,monsters:Dictionary={}) -> Dictionary:
	var flying := command in [45016,45020]
	var layout := "g2_c_sprite_change_action"
	if flying:
		layout = "g2_c_blink_to_position" if command==45016 else "g2_c_fly_to_position"
	var packet = Proto.decode(layout,Proto.unwrap(body),[1])
	if packet==null:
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
	if command==45016:
		event.blink = true
	if packet[1]!=leader:
		if peers.has(packet[1]):
			event.peer = packet[1]
		elif command==45016 and monsters.has(packet[1]):
			event.monster = packet[1]
		else:
			return {}
	return event
