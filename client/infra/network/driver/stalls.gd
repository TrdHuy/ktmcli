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
var bridge := KtmStalls.new()

func announce(body:PackedByteArray,role:int,peers:Dictionary):
	var vendor:Array = bridge.announce(body.get_string_from_utf8(),role,peers.keys())
	title = bridge.title()
	if vendor:
		peers[vendor[0]][33] = vendor[1]

func reset_visit(owner:int):
	vendor = owner
	browsing = false
	confirmed = false
	other = {}
	if pending.get("mode")=="buy":
		pending = {}

func clear():
	bridge.clear()
	title = ""
	reset_visit(-1)
	mine = {}
	visible = false
	pending = {}

func snapshot() -> Dictionary:
	var view:Dictionary = bridge.snapshot()
	var actual := {}
	if view:
		actual = {"mode":["name","sell","buy"][view.mode]}
		if view.mode!=0:
			actual.data = view.data
	return actual

func request(intent:Dictionary,role:int,riding:bool,tips:Array,nearby:Dictionary={}) -> Array:
	var notes := []
	var actual := tell(bridge.request(role,intent,riding,nearby.has(intent.get("id"))),notes)
	tips.append_array(notes)
	return actual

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

func receive(code:int,body:PackedByteArray,role:int,riding:bool,tips:Array) -> Array:
	var notes := []
	var actual := []
	var data = null
	if code==176:
		data = Proto.decode("stall_data",Proto.unwrap(body),[2])
		if data:
			bridge.inventory(role,data)
	else:
		actual = tell(bridge.response(body.get_string_from_utf8(),role,riding),notes)
	# Mirrors read by the session snapshot.
	if data and data[2]==role:
		mine = data
	elif code!=176 and body.get_string_from_utf8().get_slice(":",2)=="3" and body.get_string_from_utf8().get_slice(":",1)==str(role):
		mine = {}
	tips.append_array(notes)
	return actual
