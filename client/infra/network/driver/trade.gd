extends RefCounted

var ticket := -1
var partner := -1
var pending_peer := -1
var sheet := {}
var changed := false
var sent_lock := false
var sent_done := false
const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
var bridge := Core.create("trade",&"KtmTrade")

func native() -> bool:
	return bridge!=null and Core.mode("trade")=="native"

func clear():
	if bridge:
		bridge.clear()
	script_clear()

func script_clear():
	sheet = {}
	changed = true
	sent_lock = false
	sent_done = false
	ticket = -1
	partner = -1
	pending_peer = -1

func receive(text:String,role:int,peers:Dictionary,prompts:Array,tips:Array):
	if not bridge:
		script_receive(text,role,peers,prompts,tips)
		return
	var event:Dictionary = bridge.receive(text,role,peers.keys())
	var asked := []
	var notes := []
	announce(event,peers,asked,notes)
	if native():
		prompts.append_array(asked)
		tips.append_array(notes)
		return
	var first_prompt := prompts.size()
	var first_tip := tips.size()
	script_receive(text,role,peers,prompts,tips)
	Core.check("trade","receive "+text,[asked,notes],[prompts.slice(first_prompt),tips.slice(first_tip)])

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

func script_receive(text:String,role:int,peers:Dictionary,prompts:Array,tips:Array):
	var fields := text.split(":")
	if fields.size()<4:
		return
	for i in 4:
		if not fields[i].is_valid_int():
			return
	var result := fields[0].to_int()
	var sender := fields[1].to_int()
	var recipient := fields[2].to_int()
	var action := fields[3].to_int()
	var mine := sender==role
	var peer := recipient if mine else sender
	if (not mine and recipient!=role) or not peers.has(peer):
		return
	# One exchange window keeps its original partner until cancellation
	# or completion. A replayed agreement must not replace that binding.
	if partner>=0 and (peer!=partner or action in [1,2,3]):
		return
	if action in [4,10,11] and partner!=peer:
		return
	match action:
		1:
			if mine:
				if result>=0:
					ticket = result
					pending_peer = peer
				else:
					tips.append(failure(result,action,mine))
			elif result>=0:
				prompts.append(invitation(peers,peer,result))
		2:
			if not mine:
				tips.append("Đối phương từ chối giao dịch cùng bạn!")
		3:
			if result<0:
				tips.append(failure(result,action,mine))
			elif result==ticket and pending_peer==peer:
				partner = peer
				pending_peer = -1
				changed = true
		4:
			if not mine and result==ticket:
				script_clear()
				tips.append("Đối phương đã hủy giao dịch!")

		10:
			tips.append("Bạn đã hủy xác nhận giao dịch với %s"%peers[peer][2] if mine else "Đối phương đã hủy xác nhận!")
		11:
			script_clear()
			var message := outcome(result,mine)
			if message:
				tips.append(message)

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
	if not bridge:
		return script_invite(peer,role,peers,tips)
	var body:String = bridge.invite(role,peer,peers.has(peer))
	var actual := [172,body] if body else []
	var notes := []
	if not body and bridge.partner()<0 and not peers.has(peer):
		notes.append("Không tìm thấy người chơi tương ứng xung quanh!")
	if native():
		tips.append_array(notes)
		return actual
	var first_tip := tips.size()
	var expected := script_invite(peer,role,peers,tips)
	Core.check("trade","invite",[actual,notes],[expected,tips.slice(first_tip)])
	return expected

func script_invite(peer:int,role:int,peers:Dictionary,tips:Array) -> Array:
	if partner>=0:
		return []
	if not peers.has(peer):
		tips.append("Không tìm thấy người chơi tương ứng xung quanh!")
		return []
	return [172,"%d:%d:1:-1"%[role,peer]]

func request(data:Dictionary,role:int,cash:int=0) -> Array:
	if data.has("action"):
		return change(data,role,cash)
	if not bridge:
		return script_answer(data,role)
	var body:String = bridge.answer(role,data.role,data.ticket,data.accepted)
	var actual := [172,body] if body else []
	if native():
		return actual
	var expected := script_answer(data,role)
	Core.check("trade","answer",actual,expected)
	return expected

func script_answer(data:Dictionary,role:int) -> Array:
	if partner>=0:
		return []
	if data.accepted:
		ticket = data.ticket
		pending_peer = data.role
	return [172,"%d:%d:%d:%d"%[role,data.role,3 if data.accepted else 2,data.ticket]]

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
	if not bridge:
		script_update(body,role)
		return
	var row = Proto.decode("exchange_data",Proto.unwrap(body),[2,3])
	var accepted:bool = row!=null and bridge.update(role,row)
	if not native():
		Core.check("trade","update",accepted,script_update(body,role))

func script_update(body:PackedByteArray,role:int) -> bool:
	# The server stores the ticket as an external key. If the payload
	# also carries a nonzero ticket, it must match the active window.
	if partner<=0 or ticket<=0:
		return false
	var row = Proto.decode("exchange_data",Proto.unwrap(body),[2,3])
	if row==null or row[1] not in [0,ticket]:
		return false
	if not ((row[2]==role and row[3]==partner) or (row[2]==partner and row[3]==role)):
		return false
	sheet = row
	changed = true
	return true

func amount(field:int,id:int,initial):
	return sheet[field].get(id,initial) if sheet and sheet[field] else initial

func locked(role:int) -> bool:
	return amount(6,role,0)==1

func snapshot(role:int,peers:Dictionary) -> Dictionary:
	if not bridge:
		return script_snapshot(role,peers)
	var actual := present(bridge.snapshot(role),peers)
	if native():
		return actual
	var expected := script_snapshot(role,peers)
	Core.check("trade","snapshot",actual,expected)
	return expected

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

func script_snapshot(role:int,peers:Dictionary) -> Dictionary:
	if not changed:
		return {}
	changed = false
	if partner<0:
		return {"open":false}
	var valid := not sheet.is_empty() and partner in [sheet[2],sheet[3]]
	return {"open":true,"ticket":ticket,"confirmed":locked(role),"name":peers.get(partner,{}).get(2,""),"valid":valid,
		"mine":amount(4,role,[]),"theirs":amount(4,partner,[]),"offer":amount(5,role,0),
		"receive":amount(5,partner,0),"fixed":sent_lock or locked(role),"other":locked(partner),
		"ready":not sent_done and locked(role) and locked(partner)}

# The exchange ticket and partner, read through the core in native mode.
func current_ticket() -> int:
	if not bridge:
		return ticket
	if not native():
		Core.check("trade","ticket",bridge.ticket(),ticket)
		return ticket
	return bridge.ticket()

func current_partner() -> int:
	if not bridge:
		return partner
	if not native():
		Core.check("trade","partner",bridge.partner(),partner)
		return partner
	return bridge.partner()

func change(data:Dictionary,role:int,cash:int) -> Array:
	if not bridge:
		return script_change(data,role,cash)
	var action:int = data.action
	var row:Dictionary = data.get("row",{})
	var amount:int = row.get("amount",0) if action in [5,6] else data.get("amount",0)
	var body:String = bridge.change(role,action,data.get("ticket",-2),amount,row.get("id",0),row.get("locked",false),cash)
	var actual := [172,body] if body else []
	if native():
		return actual
	var expected := script_change(data,role,cash)
	Core.check("trade","change %d"%action,actual,expected)
	return expected

func script_change(data:Dictionary,role:int,cash:int) -> Array:
	if partner<0 or ticket<0 or data.action not in [4,5,6,7,9,11]:
		return []
	if data.get("ticket",ticket)!=ticket:
		return []
	var value := ticket
	var peer := partner
	match data.action:
		4:
			script_clear()
		5,6:
			if data.row.amount<=0 or (data.action==5 and data.row.locked):
				return []
			value = data.row.id
		7:
			if sent_lock or locked(role) or data.amount<0 or data.amount>cash:
				return []
			value = data.amount
		9:
			if sent_lock or locked(role) or not sheet or partner not in [sheet[2],sheet[3]]:
				return []
			sent_lock = true
		11:
			if sent_done or not locked(role) or not locked(peer):
				return []
			sent_done = true
	return [172,"%d:%d:%d:%d"%[role,peer,data.action,value]]
