extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Charts = preload("res://infra/network/driver/boards.gd")
const Shells = preload("res://infra/network/driver/shells.gd")
const Rounds = preload("res://infra/network/driver/rounds.gd")
const Prayer = preload("res://infra/network/driver/prayer.gd")

static func request(op:String,data:Dictionary) -> Array:
	match op:
		"shells":
			if data.action in [0,1,2,3]:
				return [50072,"%d:%d"%[data.action,data.bet if data.action==1 else -1]]
		"rounds":
			if data.action in [-1,0,1,2,3,4]:
				return [50095,str(data.action)]
		"draw":
			if data.action==1 and data.method in [1,2,3]:
				return [50154,"1:%d"%data.method]
			if data.action==2:
				return [50154,"2"]
		"prayer":
			if data.action in [0,1,2]:
				return [50135,str(data.action)]
		"standings":
			if Charts.OPTIONS.has(data.event):
				return [Charts.OPTIONS[data.event],""]
	return []

static func receive(code:int,body:PackedByteArray,boards:Array,tips:Array):
	var entry
	match code:
		50072:
			entry = Shells.read(body)
		50095:
			entry = Rounds.decode(body)
		50135:
			entry = Prayer.decode(body)
		50154:
			entry = Proto.decode("g2_c_lucky_circle",Proto.unwrap(body),[3])
			if not entry or not entry[3]:
				tips.append("Dữ liệu vòng quay bị lỗi, hãy thử lại!")
				return
			# Open, start, claim and button-state replies use different field counts.
			var fields:Array = entry[3]
			if fields[0] not in [0,1,2,3]:
				return
			if fields.size()<[1,2,1,3][fields[0]]:
				tips.append("Thông tin vòng quay bị lỗi!")
				return
		_:
			entry = Charts.decode(code,body)
			if entry==null and code in [26,50081,50124]:
				tips.append("Chưa có thông tin chiến công!" if code==50124 else "Bảng xếp hạng chưa cập nhật!")
	if entry:
		boards.append([code,entry])
