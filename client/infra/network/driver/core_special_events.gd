extends RefCounted

const Events = preload("res://infra/network/driver/special_events.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
enum Draw { ACCEPT, IGNORE, SHORT, MISSING }
var mode := str(ProjectSettings.get_setting("ktmcore/welfare","script"))
var codec:RefCounted
var announced := false

func _init():
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmActivityCodec"):
			codec = ClassDB.instantiate(&"KtmActivityCodec")
		else:
			push_error("KTM_WELFARE missing extension")

func request(op:String,data:Dictionary) -> Array:
	if not codec:
		return Events.request(op,data)
	var packet:Array = codec.event_request(op,data)
	if mode=="compare":
		var original := Events.request(op,data)
		if packet!=original:
			push_error("KTM_WELFARE mismatch event request")
		return original
	return packet

func receive(code:int,body:PackedByteArray,boards:Array,tips:Array):
	if not codec or code not in [50072,50095,50135,50154]:
		Events.receive(code,body,boards,tips)
		return
	var entry
	var messages := []
	match code:
		50072: entry = codec.shells(body)
		50095: entry = codec.rounds(body)
		50135: entry = codec.prayer(body)
		50154:
			var data = Proto.decode("g2_c_lucky_circle",Proto.unwrap(body),[3])
			match codec.draw_status(data[3] if data and data[3] else []):
				Draw.ACCEPT: entry = data
				Draw.SHORT: messages.append("Thông tin vòng quay bị lỗi!")
				Draw.MISSING: messages.append("Dữ liệu vòng quay bị lỗi, hãy thử lại!")
	var updates := [[code,entry]] if entry else []
	if mode=="compare":
		var expected := []
		var original := []
		Events.receive(code,body,expected,original)
		if expected!=updates or messages!=original:
			push_error("KTM_WELFARE mismatch event "+str(code))
		updates = expected
		messages = original
	if not announced and updates:
		print("KTM_WELFARE ",mode," EVENTS")
		announced = true
	boards.append_array(updates)
	tips.append_array(messages)
