extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")
const Dialog = preload("res://src/infra/network/driver/lua_dialog.gd")
const Layouts = preload("res://src/infra/network/driver/layouts.gd")

func compare_request(dialog, core, wire, identity):
	var expected = dialog.reply(identity)
	var reply = core.reply(identity)
	if not expected:
		assert(reply.is_empty())
		return
	assert(expected.command == reply[0])
	var schema := "c2_g_lua_item_dialog" if reply[0]==50031 else "c2_g_lua_npcdialog"
	assert(expected.body == wire.encode_message(schema,reply[1]))

func _initialize():
	var wire = ClassDB.instantiate(&"KtmProtobufCodec")
	assert(wire.configure(Layouts.TYPES,Layouts.INITIAL))
	var core = ClassDB.instantiate(&"KtmDialog")
	var dialog := Dialog.new()
	dialog.catalog = {"8":{"Name":"Box"}}
	var residents := {7:[0,1,2,"Guide"]}
	var previous := {}
	for item in [false,true]:
		var schema := "g2_c_lua_item_dialog" if item else "g2_c_lua_npcdialog"
		var code := 50030 if item else 50005
		var start := 4 if item else 3
		for selectable in [false,true]:
			for rewards in [[],[{1:15,2:3,3:1},{1:4,2:7}]]:
				var record := {1:9,2:8 if item else 7}
				if item:
					record[3] = 61
				record[start] = "Chào"
				record[start+1] = {1:"Next"}
				record[start+2] = rewards
				record[start+3] = selectable
				record[start+4] = {3:"value"}
				var body := Proto.encode(schema,record)
				dialog.receive(code,body)
				core.receive(code,wire.decode_message(schema,body,[]),dialog.catalog)
				dialog.receive(50136,PackedByteArray())
				core.receive(50136,{},dialog.catalog)
				if item:
					var bad = record.duplicate(true)
					bad[2] = 99
					dialog.receive(code,Proto.encode(schema,bad))
					core.receive(code,bad,dialog.catalog)
				var view := dialog.take(residents)
				assert(view == core.take(residents) and core.take(residents).is_empty())
				compare_request(dialog,core,wire,previous)
				for change in [{"choice":1},{"choice":2},{"item":0},{"item":1},{"item":2},{"item":-1},{"id":3,"choice":1},{"db_id":62,"item":0}]:
					var input := view.duplicate(true)
					input.merge(change,true)
					compare_request(dialog,core,wire,input)
					previous = input
	dialog.receive(50033,PackedByteArray())
	core.receive(50033,{},dialog.catalog)
	assert(dialog.take({}) == core.take({}))
	compare_request(dialog,core,wire,previous)
	core.reset()
	assert(core.take({}).is_empty())
	mailbox(wire)
	print("PASS core dialog parity")
	quit()

func mailbox(wire):
	const Mail = preload("res://src/infra/network/driver/mail.gd")
	var original := Mail.new()
	var core = ClassDB.instantiate(&"KtmMailbox")
	var types := Layouts.TYPES.duplicate()
	var initial := Layouts.INITIAL.duplicate(true)
	types["mail_list"] = "*mail_data"
	initial["mail_list"] = {1:[]}
	assert(wire.configure(types,initial))
	for refresh in [false,true,false]:
		var intent := {"action":"list","refresh":refresh}
		assert(original.request(intent,7) == core.request(intent,7))
		var body = wire.encode_message("mail_list",{1:[{1:4,10:1},{1:3},{1:4,10:1,13:55,14:10}]})
		original.receive(365,body)
		core.inbox(wire.decode_message("mail_list",body,[])[1])
		assert(original.snapshot() == core.snapshot())
		assert(original.snapshot() == core.snapshot())
		for id in [0,3,4,7]:
			for action in ["read","claim","delete","missing"]:
				intent = {"action":action,"id":id}
				assert(original.request(intent,7) == core.request(intent,7))
			body = Proto.encode("mail_data",{1:id,12:"test",15:[{1:2,2:9,9:2}]})
			var msg := original.receive(366,body)
			var detail = wire.decode_message("mail_data",body,[1])
			assert(core.read(detail if detail!=null else {}) == msg.is_empty())
			assert(original.snapshot() == core.snapshot())
		for event in [[367,"-125:7:4"],[368,"7:4:-101"],[367,"-120:7:4"],[367,"bad"],[367,"1:7:4"],[368,"7:3:1"]]:
			var error := original.receive(event[0],event[1].to_utf8_buffer())
			var status = core.acknowledge(event[0],event[1])
			assert((status==null) == error.is_empty())
			assert(original.snapshot() == core.snapshot())
	original.clear()
	core.clear()
	assert(original.snapshot() == core.snapshot())
