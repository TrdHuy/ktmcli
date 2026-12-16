extends "res://infra/network/driver/mail.gd"

var core = preload("res://infra/network/driver/core_groups.gd").new(&"KtmMailbox","MAIL")

func clear():
	core.clear()
	super.clear()

func snapshot() -> Dictionary:
	return core.publish(super.snapshot())

func request(intent:Dictionary,role:int) -> Array:
	if not core.bridge:
		return super.request(intent,role)
	var packet:Array = core.bridge.request(intent,role)
	if core.mode=="compare":
		var original := super.request(intent,role)
		core.check(packet==original,"request")
		return original
	if intent.action=="list":
		reopening = not intent.get("refresh",false)
	return packet

func receive(code:int,body:PackedByteArray) -> String:
	if not core.bridge:
		return super.receive(code,body)
	var note := ""
	match code:
		365:
			var list = Proto.parse(PackedStringArray(["*mail_data"]),{1:[]},Proto.unwrap(body))
			if list!=null:
				core.bridge.inbox(list[1])
		366:
			var row = Proto.decode("mail_data",Proto.unwrap(body),[1])
			if row==null or not core.bridge.read(row):
				note = "Không tìm thấy dữ liệu thư!"
		367,368:
			var status = core.bridge.acknowledge(code,body.get_string_from_utf8())
			if status!=null:
				if code==367:
					note = ERRORS.get(status,"Không thể nhận vật phẩm đính kèm, mã lỗi %d!"%status)
				else:
					note = ERRORS[-100] if status==-100 else "Có vật phẩm đính kèm hoặc tiền chưa nhận, không thể xóa thư!"
	var view:Dictionary = core.bridge.snapshot()
	if view:
		core.received = true
	if core.mode=="compare":
		var dirty := changed
		var dirty_open := open
		changed = false
		var original := super.receive(code,body)
		core.check(note==original and changed!=view.is_empty(),"result "+str(code))
		if view:
			core.check(view.letters==letters.values() and selected==view.selected and detail_visible==view.detail and open==(dirty_open or view.open),"cache")
		changed = changed or dirty
		return original
	if view:
		letters.clear()
		for row in view.letters:
			letters[row[1]] = row
		selected = view.selected
		open = open or view.open
		detail_visible = view.detail
		if code==365:
			reopening = false
		changed = true
	return note
