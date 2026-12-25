extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
static var scene_events_core := KtmSceneEvents.new()

# ktmcore/scene: the sit request and the meaning of each posture packet come
# from ktmcore state/scene.
static func sit(point:Vector2,direction:int,now:int) -> PackedByteArray:
	return Proto.encode("c2_g_sprite_change_action",scene_events_core.sit(int(point.x),int(point.y),direction,now))

static func read(command:int,body:PackedByteArray,leader:int,peers:Dictionary,monsters:Dictionary={}) -> Dictionary:
	var layout := "g2_c_sprite_change_action"
	if command==45016:
		layout = "g2_c_blink_to_position"
	elif command==45020:
		layout = "g2_c_fly_to_position"
	var packet = Proto.decode(layout,Proto.unwrap(body),[1])
	if packet==null:
		return {}
	var id:int = packet[1]
	var value:Dictionary = scene_events_core.posture(command,packet,leader,peers.has(id),monsters.has(id))
	if value.is_empty():
		return {}
	var event := {"point":value.point,"direction":value.direction}
	if value.flight:
		event.merge({"flight":true,"duration":value.duration})
	else:
		event.posture = value.action
	if value.blink:
		event.blink = true
	if value.monster:
		event.monster = id
	elif id!=leader:
		event.peer = id
	return event
