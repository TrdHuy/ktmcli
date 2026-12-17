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
const Core = preload("res://infra/network/driver/core_mode.gd")
var bridge := Core.create("stalls",&"KtmStalls")

func native() -> bool:
	return bridge!=null and Core.mode("stalls")=="native"

func announce(body:PackedByteArray,role:int,peers:Dictionary):
	if not bridge:
		script_announce(body,role,peers)
		return
	var vendor:Array = bridge.announce(body.get_string_from_utf8(),role,peers.keys())
	if native():
		title = bridge.title()
		if vendor:
			peers[vendor[0]][33] = vendor[1]
		return
	script_announce(body,role,peers)
	var fields := body.get_string_from_utf8().split(":")
	var expected := []
	if fields.size()==2 and fields[0].is_valid_int() and fields[0].to_int()!=role and peers.has(fields[0].to_int()):
		expected = [fields[0].to_int(),fields[1]]
	Core.check("stalls","announce",[vendor,bridge.title()],[expected,title])

func script_announce(body:PackedByteArray,role:int,peers:Dictionary):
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
	if bridge:
		bridge.clear()
	title = ""
	reset_visit(-1)
	mine = {}
	visible = false
	pending = {}

func snapshot() -> Dictionary:
	if not bridge:
		return script_snapshot()
	var view:Dictionary = bridge.snapshot()
	var actual := {}
	if view:
		actual = {"mode":["name","sell","buy"][view.mode]}
		if view.mode!=0:
			actual.data = view.data
	if native():
		return actual
	var expected := script_snapshot()
	Core.check("stalls","snapshot",actual,expected)
	return expected

func script_snapshot() -> Dictionary:
	var state := pending
	pending = {}
	return state

func request(intent:Dictionary,role:int,riding:bool,tips:Array,nearby:Dictionary={}) -> Array:
	if not bridge:
		return script_request(intent,role,riding,tips,nearby)
	var notes := []
	var actual := tell(bridge.request(role,intent,riding,nearby.has(intent.get("id"))),notes)
	if native():
		tips.append_array(notes)
		return actual
	var first := tips.size()
	var expected := script_request(intent,role,riding,tips,nearby)
	Core.check("stalls","request %s"%intent.get("action"),[actual,notes],[expected,tips.slice(first)])
	return expected

# The order to send and the message for a ktmcore StallReply.
func tell(reply:Dictionary,tips:Array) -> Array:
	var status:int = reply.status
	match reply.error:
		1: tips.append(RIDING)
		2: tips.append("Mở gian hàng thất bại!")
		3: tips.append("Không tìm thấy người chơi tương ứng!")
		4:
			match reply.action:
				1: tips.append({-8:"Nơi này không thể bày bán được!",-9:"Cần đạt tối thiểu cấp 10 mới có thể bày bán!"}.get(status,"Yêu cầu mở gian hàng thất bại, mã lỗi %d!"%status))
				2: tips.append("Bắt đầu mở bán thất bại, mã lỗi %d!"%status)
				3: tips.append("Hủy gian hàng thất bại, mã lỗi %d!"%status)
				7: tips.append({-1:"Không tìm thấy người chơi tương ứng!",-2:"Không tìm thấy gian hàng tương ứng!"}.get(status,"Hiển thị gian hàng thất bại, mã lỗi %d!"%status))
				8:
					if status<=-11:
						tips.append("Số tiền mang theo không đủ!" if status==-13 else "Mặt hàng này đã được người khác mua rồi!")
					else:
						tips.append("Mua hàng thất bại, mã lỗi %d!"%status)
	return [175,reply.body] if reply.body else []

func script_request(intent:Dictionary,role:int,riding:bool,tips:Array,nearby:Dictionary={}) -> Array:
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
	if not bridge:
		return script_receive(code,body,role,riding,tips)
	var notes := []
	var actual := []
	var data = null
	if code==176:
		data = Proto.decode("stall_data",Proto.unwrap(body),[2])
		if data:
			bridge.inventory(role,data)
	else:
		actual = tell(bridge.response(body.get_string_from_utf8(),role,riding),notes)
	if native():
		# Mirrors read by the session snapshot.
		if data and data[2]==role:
			mine = data
		elif code!=176 and body.get_string_from_utf8().get_slice(":",2)=="3" and body.get_string_from_utf8().get_slice(":",1)==str(role):
			mine = {}
		tips.append_array(notes)
		return actual
	var first := tips.size()
	var expected := script_receive(code,body,role,riding,tips)
	Core.check("stalls","receive %d"%code,[actual,notes],[expected,tips.slice(first)])
	return expected

func script_receive(code:int,body:PackedByteArray,role:int,riding:bool,tips:Array) -> Array:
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
			return script_request({"action":2},role,riding,tips)
	return []
