extends "res://infra/network/driver/family.gd"

var core = preload("res://infra/network/driver/core_groups.gd").new(&"KtmFamily","FAMILY")

func clear():
	core.clear()
	super.clear()

func snapshot() -> Dictionary:
	return core.publish(super.snapshot())

func request(intent:Dictionary,role:int,member:int,tips:Array) -> Array:
	if not core.bridge or intent.action!="join":
		return super.request(intent,role,member,tips)
	var packet:Array = core.bridge.join(role,member,intent.id)
	var note := ""
	if packet.size()==1:
		note = ["","Hãy chọn một gia tộc!","Bạn có gia tộc, không thể gia nhập gia tộc khác!",
			"Gia tộc này đã đầy, hãy chọn một gia tộc khác!"][packet[0]]
		packet = []
	if core.mode=="compare":
		var messages := []
		var original := super.request(intent,role,member,messages)
		core.check(packet==original and messages==([note] if note else []),"join")
		tips.append_array(messages)
		return original
	if note:
		tips.append(note)
	return packet

func receive(code:int,body:PackedByteArray,tips:Array=[]):
	if not core.bridge:
		super.receive(code,body,tips)
		return
	var payload
	match code:
		50092:
			if roster:
				return
			payload = Proto.decode("family",Proto.unwrap(body),[1])
			if payload==null:
				tips.append("Truy vấn thông tin gia tộc thất bại, hãy thử lại!")
				return
		50085:
			if listing:
				return
			var rows = Proto.parse(PackedStringArray(["*family_info"]),{1:[]},Proto.unwrap(body))
			if rows==null:
				tips.append("Truy vấn danh sách gia tộc thất bại, hãy thử lại!")
				return
			payload = rows[1]
		50087:
			var row = Proto.decode("change_slogen_family",Proto.unwrap(body))
			if not row:
				return
			payload = row[2]
		50084,50089,50090:
			payload = body.get_string_from_utf8()
		50082:
			pass
		_:
			return
	var view:Dictionary = core.bridge.receive(code,payload)
	if view:
		core.received = true
	if core.mode=="compare":
		var previous := pending
		pending = {}
		super.receive(code,body,tips)
		core.check(view==pending,"cache "+str(code))
		if not pending:
			pending = previous
		return
	if not view:
		return
	pending = view
	if view.mode=="list":
		listing = true
		choices.clear()
		for row in view.rows:
			choices[row[1]] = row
	elif view.mode=="roster":
		roster = view.data.duplicate(true)
