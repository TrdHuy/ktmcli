extends SceneTree

const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")
const Friends = preload("res://infra/network/driver/friends.gd")
const Team = preload("res://infra/network/driver/team.gd")

func _initialize():
	var social = ClassDB.instantiate(&"KtmContacts")
	var wire = ClassDB.instantiate(&"KtmProtobufCodec")
	var types := Layouts.TYPES.duplicate()
	var initial := Layouts.INITIAL.duplicate(true)
	types["contacts"] = "*friend_data"
	initial["contacts"] = {1:[]}
	assert(wire.configure(types,initial))
	for action in ["list","add","remove","ask","reject","missing"]:
		for title in ["","An","A:B"]:
			for kind in range(-1,4):
				var request := {"action":action,"role":4,"db":7,"name":title,"kind":kind}
				assert(Friends.request(request,1) == social.request(request,1))
	for op in ["create","info","invite","request","accept","approve","decline","reject","kick","promote","leave","unknown"]:
		assert(Team.request(op,5,4) == social.team_request(op,5,4))
	var original := Friends.new()
	for packet in [[142,"contacts",{1:[{1:5,2:7},{1:4,2:3},{1:5,2:7,3:"An"}]}],
			[146,"role_data_mini",{2:6,3:"Bình"}],[146,"role_data_mini",{2:6,3:"C"}],
			[143,"friend_data",{1:-10000,2:6,3:"D"}],[143,"friend_data",{1:-10001,10:8}],
			[143,"friend_data",{1:-2}],[143,"friend_data",{1:9,2:6,3:"Bình",10:1}],
			[146,"role_data_mini",{2:8,3:"Thử"}]]:
		var body = wire.encode_message(packet[1],packet[2])
		var row = wire.decode_message(packet[1],body,[])
		var message := original.receive(packet[0],body,1)
		var event = social.receive(packet[0],row)
		assert(message.is_empty() == event.is_empty())
		if event and event[0]:
			assert(message.contains(event[0]))
		assert(original.snapshot() == social.snapshot())
		assert(original.snapshot() == social.snapshot())
	for code in [145,144]:
		for text in ["bad","1:8","3:An","9:Bình:1"]:
			var message := original.receive(code,text.to_utf8_buffer(),1)
			var event = social.notice(code,text,1)
			assert(message.is_empty() == event.is_empty())
			if event:
				assert(message.contains(event[0]))
			assert(original.snapshot() == social.snapshot())
	print("PASS core social parity")
	quit()
