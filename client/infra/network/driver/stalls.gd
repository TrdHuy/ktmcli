extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const RIDING := "Trong trạng thái cưỡi không thể mở sạp hàng!"
var mine := {}
var title := ""
var other := {}
# The command result contains the viewer ID, never the vendor ID.
# Retain the requested vendor until the matching inventory arrives.
var vendor := 0
var confirmed := false
var visible := false
var browsing := false
var pending := {}

func announce(body:PackedByteArray,role:int,peers:Dictionary):
	var fields := body.get_string_from_utf8().split(":")
	if fields.size()!=2 or not fields[0].is_valid_int():
		return
	var id := fields[0].to_int()
	if id==role:
		title = fields[1]
	elif peers.has(id):
		peers[id][33] = fields[1]

func reset_visit(owner:int):
	vendor = owner
	browsing = false
	confirmed = false
	other = {}
	if pending.get("mode")=="buy":
		pending = {}

func publish_visit():
	if not confirmed or not other or vendor!=other[2]:
		return
	browsing = true
	pending = {"mode":"buy","data":other.duplicate(true)}

func clear():
	title = ""
	reset_visit(-1)
	mine = {}
	visible = false
	pending = {}

func snapshot() -> Dictionary:
	var state := pending
	pending = {}
	return state

func request(intent:Dictionary,role:int,riding:bool,tips:Array,nearby:Dictionary={}) -> Array:
	var action:int = intent.action
	var id := -1
	var value := ""
	match action:
		1,2:
			if action==2 and not mine:
				tips.append("Mở gian hàng thất bại!")
				return []
			if riding:
				tips.append(RIDING)
				return []
		3:
			visible = false
		4:
			if not visible or intent.price<1 or intent.price>10000000:
				return []
			id = intent.id
			value = str(intent.price)
		5:
			if not visible or not mine or not mine[6] or not mine[6].has(intent.id):
				return []
			id = intent.id
		6:
			value = intent.get("text","")
			if value.is_empty():
				return []
		7:
			if not nearby.has(intent.id):
				tips.append("Không tìm thấy người chơi tương ứng!")
				return []
			id = intent.id
			reset_visit(id)
		8:
			if not browsing or not other or not other[6] or not other[6].has(intent.id):
				return []
			if intent.get("vendor")!=other[2] or intent.get("price")!=other[6][intent.id]:
				return []
			if not other[5] or not other[5].any(func(row):return row[1]==intent.id and row[2]==intent.get("kind") and row[9]==intent.get("amount")):
				return []
			id = other[2]
			value = str(intent.id)
		0:
			reset_visit(-1)
			return []
		_:
			return []
	return [175,"%d:%d:%d:%s"%[role,action,id,value]]

func receive(code:int,body:PackedByteArray,role:int,riding:bool,tips:Array) -> Array:
	if code==176:
		var data = Proto.decode("stall_data",Proto.unwrap(body),[2])
		if data and data[2]==role:
			mine = data
			if visible:
				pending = {"mode":"sell","data":mine.duplicate(true)}
		elif data and data[2]>0 and vendor in [0,data[2]]:
			vendor = data[2]
			other = data
			publish_visit()
		return []
	var parts := body.get_string_from_utf8().split(":")
	if parts.size()<3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or parts[1].to_int()!=role:
		return []
	var status := parts[0].to_int()
	match parts[2]:
		"1":
			if status<0:
				tips.append({-8:"Nơi này không thể bày bán được!",-9:"Cần đạt tối thiểu cấp 10 mới có thể bày bán!"}.get(status,"Yêu cầu mở gian hàng thất bại, mã lỗi %d!"%status))
			elif mine:
				pending = {"mode":"name"}
		"2":
			if status<0:
				tips.append("Bắt đầu mở bán thất bại, mã lỗi %d!"%status)
			elif mine and not visible:
				visible = true
				pending = {"mode":"sell","data":mine.duplicate(true)}
		"3":
			if status<0:
				tips.append("Hủy gian hàng thất bại, mã lỗi %d!"%status)
			mine = {}
			visible = false
		"7":
			if status<0:
				tips.append({-1:"Không tìm thấy người chơi tương ứng!",-2:"Không tìm thấy gian hàng tương ứng!"}.get(status,"Hiển thị gian hàng thất bại, mã lỗi %d!"%status))
				reset_visit(-1)
			elif vendor>0 and not confirmed:
				confirmed = true
				publish_visit()
		"8":
			if status<=-11:
				tips.append("Số tiền mang theo không đủ!" if status==-13 else "Mặt hàng này đã được người khác mua rồi!")
			elif status<0:
				tips.append("Mua hàng thất bại, mã lỗi %d!"%status)
		"6":
			return request({"action":2},role,riding,tips)
	return []
