extends RefCounted

var ticket := -1
var partner := -1
var pending_peer := -1
var sheet := {}
var changed := false
var sent_lock := false
var sent_done := false
const Proto = preload("res://infra/network/driver/proto.gd")
var bridge := KtmTrade.new()

func clear():
	bridge.clear()
	clear_view()

func clear_view():
	sheet = {}
	changed = true
	sent_lock = false
	sent_done = false
	ticket = -1
	partner = -1
	pending_peer = -1

func receive(text:String,role:int,peers:Dictionary,prompts:Array,tips:Array):
	var event:Dictionary = bridge.receive(text,role,peers.keys())
	var asked := []
	var notes := []
	announce(event,peers,asked,notes)
	prompts.append_array(asked)
	tips.append_array(notes)

# Texts for a ktmcore TradeNotice: none, request, declined, failed, canceled,
# unlocked, then the completion results.
func announce(event:Dictionary,peers:Dictionary,prompts:Array,tips:Array):
	var peer:int = event.peer
	var result:int = event.result
	match event.notice:
		1:
			prompts.append(invitation(peers,peer,result))
		2:
			tips.append("Đối phương từ chối giao dịch cùng bạn!")
		3:
			tips.append(failure(result,event.action,event.mine))
		4:
			tips.append("Đối phương đã hủy giao dịch!")
		5:
			tips.append("Bạn đã hủy xác nhận giao dịch với %s"%peers[peer][2] if event.mine else "Đối phương đã hủy xác nhận!")
		0:
			pass
		_:
			var message := outcome(result,event.mine)
			if message:
				tips.append(message)

func invitation(peers:Dictionary,peer:int,result:int) -> Dictionary:
	var question := "%s muốn giao dịch cùng bạn, xác nhận không?"%peers[peer][2]
	return {1:0,2:0,3:"Yêu cầu giao dịch",4:question,5:["1"],
		"highlights":[[peers[peer][2],"47b9ff"]],
		"trade":{"op":"trade","role":peer,"ticket":result}}

func failure(code:int,action:int,mine:bool) -> String:
	match code:
		-1:
			if action==3 and mine:
				return "Đối phương đã Offline, không thể giao dịch!"
			return "Đối phương đã Offline, không thể thực hiện giao dịch!"
		-2:
			if not mine:
				return "Đối phương đang tiến hành giao dịch cùng người khác!"
			return "Đối phương đang thực hiện giao dịch cùng người khác!"
		-3,-4:
			return "Khoảng cách đến đối phương quá xa!" if mine else "Khoảng cách quá xa!"
		-10:
			if action==1:
				return "Đã gửi yêu cầu giao dịch đến đối phương trước đó, hãy kiên nhẫn chờ phản hồi!"
			if not mine:
				return "Bạn đang thực hiện giao dịch, không thể thực hiện thêm!"
	if action==1:
		return "Gửi yêu cầu giao dịch thất bại, mã lỗi: %d!"%code
	return "Giao dịch thất bại, mã lỗi: %d!"%code

func invite(peer:int,role:int,peers:Dictionary,tips:Array) -> Array:
	var body:String = bridge.invite(role,peer,peers.has(peer))
	var actual := [172,body] if body else []
	var notes := []
	if not body and bridge.partner()<0 and not peers.has(peer):
		notes.append("Không tìm thấy người chơi tương ứng xung quanh!")
	tips.append_array(notes)
	return actual

func request(data:Dictionary,role:int,cash:int=0) -> Array:
	if data.has("action"):
		return change(data,role,cash)
	var body:String = bridge.answer(role,data.role,data.ticket,data.accepted)
	return [172,body] if body else []

func outcome(result:int,mine:bool) -> String:
	if result>=0:
		return "Giao dịch thành công!"
	if not mine:
		match result:
			-1: return "Giao dịch thất bại, túi của bạn đã đầy!"
			-11: return "Giao dịch thất bại, túi của đối phương đã đầy!"
			-2: return "Giao dịch thất bại, số bạc của đối phương mang theo không đủ!"
		return ""
	match result:
		-1,-1001: return "Giao dịch thất bại, túi đồ của đối phương đã đầy!"
		-11,-1011: return "Giao dịch thất bại, túi đồ của bạn đã đầy!"
		-2: return "Giao dịch thất bại, số bạc mang theo không đủ!"
		-12: return "Giao dịch thất bại, số bạc của đối phương mang theo không đủ!"
	return ""

func update(body:PackedByteArray,role:int):
	var row = Proto.decode("exchange_data",Proto.unwrap(body),[2,3])
	if row!=null:
		bridge.update(role,row)

func amount(field:int,id:int,initial):
	return sheet[field].get(id,initial) if sheet and sheet[field] else initial

func locked(role:int) -> bool:
	return amount(6,role,0)==1

func snapshot(role:int,peers:Dictionary) -> Dictionary:
	return present(bridge.snapshot(role),peers)

func present(state:Dictionary,peers:Dictionary) -> Dictionary:
	if state.is_empty():
		return {}
	if not state.open:
		return {"open":false}
	var mine:Dictionary = state.mine
	var theirs:Dictionary = state.theirs
	return {"open":true,"ticket":state.ticket,"confirmed":mine.lock==1,"name":peers.get(state.peer,{}).get(2,""),
		"valid":state.valid,"mine":mine.items,"theirs":theirs.items,"offer":mine.silver,
		"receive":theirs.silver,"fixed":state.fixed,"other":theirs.lock==1,"ready":state.ready}

# The exchange ticket and partner, read through the core.
func current_ticket() -> int:
	return bridge.ticket()

func current_partner() -> int:
	return bridge.partner()

func change(data:Dictionary,role:int,cash:int) -> Array:
	var action:int = data.action
	var row:Dictionary = data.get("row",{})
	var amount:int = row.get("amount",0) if action in [5,6] else data.get("amount",0)
	var body:String = bridge.change(role,action,data.get("ticket",-2),amount,row.get("id",0),row.get("locked",false),cash)
	return [172,body] if body else []
