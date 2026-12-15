extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const ERRORS := {
	-100:"Thư không tồn tại!",
	-115:"Thư này không gửi cho bạn!",
	-120:"Thư này không có vật phẩm hoặc tiền đính kèm!",
	-121:"Thư này không có vật phẩm hoặc tiền đính kèm!",
	-125:"Túi đã đầy, không thể nhận vật phẩm đính kèm!"
}
var letters := {}
var selected := 0
var changed := false
var open := false
var reopening := false
var detail_visible := false

func clear():
	letters.clear()
	selected = 0
	changed = false
	open = false
	reopening = false
	detail_visible = false

func snapshot() -> Dictionary:
	if not changed:
		return {}
	var state := {"open":open,"letters":letters.values().duplicate(true),"selected":selected,"detail":detail_visible}
	changed = false
	open = false
	return state

func request(intent:Dictionary,role:int) -> Array:
	if intent.action=="list":
		reopening = not intent.get("refresh",false)
		return [365,str(role)]
	var id:int = intent.id
	if not letters.has(id):
		return []
	var body := "%d:%d"%[role,id]
	match intent.action:
		"read":
			return [366,body]
		"claim":
			if letters[id][10]==1:
				return [367,body]
		"delete":
			return [368,body]
	return []

func receive(code:int,body:PackedByteArray) -> String:
	match code:
		365:
			var rows = Proto.parse(PackedStringArray(["*mail_data"]),{1:[]},Proto.unwrap(body))
			if rows==null:
				return ""
			letters.clear()
			for row in rows[1]:
				letters[row[1]] = row
			if reopening or not letters.has(selected):
				selected = 0
			reopening = false
			open = true
		366:
			var detail = Proto.decode("mail_data",Proto.unwrap(body),[1])
			if detail==null or not letters.has(detail[1]):
				return "Không tìm thấy dữ liệu thư!"
			selected = detail[1]
			letters[selected][8] = 1
			for key in [12,15]:
				letters[selected][key] = detail[key]
		367,368:
			var fields := body.get_string_from_utf8().split(":")
			if fields.size()!=3:
				return ""
			for field in fields:
				if not field.is_valid_int():
					return ""
			var result := int(fields[0 if code==367 else 2])
			var id := int(fields[2 if code==367 else 1])
			if code==367 and result!=1:
				return ERRORS.get(result,"Không thể nhận vật phẩm đính kèm, mã lỗi %d!"%result)
			if code==368 and result in [-100,-101]:
				return ERRORS[-100] if result==-100 else "Có vật phẩm đính kèm hoặc tiền chưa nhận, không thể xóa thư!"
			if not letters.has(id):
				return ""
			if code==367:
				selected = id
				for key in [10,13,14]:
					letters[id][key] = 0
				letters[id][15] = []
			else:
				letters.erase(id)
				if selected==id:
					selected = 0
		_:
			return ""
	detail_visible = code in [366,367]
	changed = true
	return ""
