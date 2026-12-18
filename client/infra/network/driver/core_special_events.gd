extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Charts = preload("res://infra/network/driver/boards.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")
enum Draw { ACCEPT, IGNORE, SHORT, MISSING }
var codec:RefCounted
var messages_codec:RefCounted
var announced := false

func _init():
	if not configure_messages():
		push_error("KTM_WELFARE missing extension schema")
		return
	codec = KtmActivityCodec.new()

func configure_messages() -> bool:
	messages_codec = KtmProtobufCodec.new()
	var types := {"teams":"*team_battle_info"}
	var defaults := {"teams":{1:[]}}
	var pending := Charts.TYPES.values()+["team_battle_info","g2_c_lucky_circle"]
	while pending:
		var key:String = pending.pop_back()
		if types.has(key):
			continue
		types[key] = Layouts.TYPES[key]
		if Layouts.INITIAL.has(key):
			defaults[key] = Layouts.INITIAL[key]
		for field in types[key].split(" "):
			var nested:String = field.lstrip("*%")
			if Layouts.TYPES.has(nested):
				pending.append(nested)
	return messages_codec.configure(types,defaults)

func request(op:String,data:Dictionary) -> Array:
	return codec.event_request(op,data)

func receive(code:int,body:PackedByteArray,boards:Array,tips:Array):
	var entry
	var messages := []
	match code:
		50072: entry = codec.shells(body)
		50095: entry = codec.rounds(body)
		50135: entry = codec.prayer(body)
		50154:
			var data = messages_codec.decode_message("g2_c_lucky_circle",Proto.unwrap(body),[3])
			match codec.draw_status(data[3] if data and data[3] else []):
				Draw.ACCEPT: entry = data
				Draw.SHORT: messages.append("Thông tin vòng quay bị lỗi!")
				Draw.MISSING: messages.append("Dữ liệu vòng quay bị lỗi, hãy thử lại!")
		_:
			if code==26:
				entry = messages_codec.decode_message("teams",Proto.unwrap(body),[])
				if entry and not entry[1]:
					entry = null
			elif Charts.TYPES.has(code):
				entry = messages_codec.decode_message(Charts.TYPES[code],Proto.unwrap(body),[])
			if entry==null and code in [26,50081,50124]:
				messages.append("Chưa có thông tin chiến công!" if code==50124 else "Bảng xếp hạng chưa cập nhật!")
	var updates := [[code,entry]] if entry else []
	if not announced and updates:
		print("KTM_WELFARE native EVENTS")
		announced = true
	boards.append_array(updates)
	tips.append_array(messages)
