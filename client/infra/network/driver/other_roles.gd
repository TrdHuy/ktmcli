extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
static var scene_events_core := KtmSceneEvents.new()

# ktmcore/scene: lookup requests and which replies list a person come from ktmcore.
static func request(intent:Dictionary,role:int) -> Array:
	return scene_events_core.lookup(intent.action,role if intent.action=="rank" else int(intent.get("role",0)),
		str(intent.get("name","")),int(intent.get("type",0)),int(intent.get("page",0)))

static func receive(code:int,body:PackedByteArray,people:Array,tips:Array):
	var data := Proto.unwrap(body)
	var row
	match code:
		50065:
			row = Proto.parse(PackedStringArray(["*role_data_mini"]),{1:[]},data)
		50066,50099:
			row = Proto.decode("role_data_mini",data,[2])
		50076:
			row = Proto.decode("ranking",data)
		111:
			row = Proto.decode("role_data",data,[1])
	var decided := []
	var warned := []
	if row!=null and scene_events_core.people(code,row):
		decided.append([code,row])
	elif code==111:
		warned.append("Kiểm tra thông tin người chơi thất bại, hãy thử lại sau giây lát!")
	people.append_array(decided)
	tips.append_array(warned)
