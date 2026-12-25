extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const TITLES := ["Hảo hữu","Chặn","Kẻ thù"]
var contacts := {}
var requests := {}
var open := false
var changed := false

func clear():
	contacts.clear()
	requests.clear()
	open = false
	changed = false

func snapshot() -> Dictionary:
	if not changed:
		return {}
	var view := {"open":open,"contacts":contacts.values(),"requests":requests.values()}
	changed = false
	open = false
	return view

static func request(intent:Dictionary,me:int) -> Array:
	match intent.action:
		"list":
			return [142,str(me)]
		"add":
			if not intent.name or ":" in intent.name or intent.kind not in [0,1,2]:
				return []
			return [143,"-1:%d:%s:%d"%[intent.role,intent.name,intent.kind]]
		"remove":
			return [144,"%d:%d"%[intent.db,me]]
		"ask":
			return [146,str(intent.role)]
		"reject":
			return [145,str(intent.role)]
	return []

func receive(code:int,body:PackedByteArray,me:int) -> String:
	match code:
		142:
			var list = Proto.parse(PackedStringArray(["*friend_data"]),{1:[]},Proto.unwrap(body))
			if list==null:
				return ""
			contacts.clear()
			for friend in list[1]:
				contacts[friend[1]] = friend
			open = true
			changed = true
		143:
			var friend = Proto.decode("friend_data",Proto.unwrap(body),[1])
			if friend==null:
				return ""
			var title:String = TITLES[clampi(friend[10],0,2)]
			if friend[1]<0:
				match friend[1]:
					-10000: return "Người chơi không tồn tại!"
					-10001: return "Danh sách %s đã đầy!"%title
				return ""
			contacts[friend[1]] = friend
			requests.erase(friend[2])
			changed = true
			return "Thêm %s vào danh sách %s thành công!"%[friend[3],title]
		144:
			var fields := body.get_string_from_utf8().split(":")
			if fields.size()==3 and fields[0].is_valid_int():
				contacts.erase(int(fields[0]))
				changed = true
				return "Xóa quan hệ với %s!"%fields[1]
		145:
			var fields := body.get_string_from_utf8().split(":")
			if fields.size()==2 and fields[0].is_valid_int():
				if int(fields[0])!=me:
					return "%s từ chối lời mời kết bạn của bạn."%fields[1]
				if fields[1].is_valid_int():
					requests.erase(int(fields[1]))
					changed = true
		146:
			var guest = Proto.decode("role_data_mini",Proto.unwrap(body),[2,3])
			if guest!=null:
				if not requests.has(guest[2]):
					requests[guest[2]] = guest
					changed = true
				return "%s muốn kết hảo hữu với bạn!"%guest[3]
	return ""
