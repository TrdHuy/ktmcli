extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")
const Layouts = preload("res://src/infra/network/driver/layouts.gd")
const Friends = preload("res://src/infra/network/driver/friends.gd")
const Team = preload("res://src/infra/network/driver/team.gd")

func _initialize():
	var social = ClassDB.instantiate(&"KtmContacts")
	var wire = ClassDB.instantiate(&"KtmProtobufCodec")
	var types := Layouts.TYPES.duplicate()
	var initial := Layouts.INITIAL.duplicate(true)
	types["contacts"] = "*friend_data"
	types["attributes"] = "*team_member_attributes"
	initial["attributes"] = {1:[]}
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
	compare_team(wire)
	print("PASS core social parity")
	quit()

func compare_team(wire):
	var native = ClassDB.instantiate(&"KtmTeam")
	var original := Team.new()
	var serial := original.has_method("take_invite")
	var peers := {2:{34:0,35:0},3:{34:0,35:0}}
	var actual := peers.duplicate(true)
	var roster := {1:8,2:2,3:[{2:3,3:"a"},{2:2,3:"b"}]}
	for test in [[50016,"","8:2:a"],[50016,"","9:3:b"],[50017,"","8"],[50027,"role_data_mini",{2:3,3:"A"}],
			[50019,"","1:3:0"],[50018,"team_info",roster],[50020,"team_info",{1:8,2:2,3:[{2:2,3:"b"}]}],
			[50020,"team_info",roster],[50022,"","2:b"],[50026,"","3:9:3"],
			[50024,"team_member_changed",{1:4,7:1,8:"c"}],[50023,"attributes",{1:[{1:2,2:3,5:100}]}],
			[50021,"team_member_changed",{1:4,7:0,8:"c"}],[50025,"",""]]:
		var code: int = test[0]
		if test[1]=="":
			original.ingest(code,test[2].to_utf8_buffer(),1,peers)
			native.text(code,test[2],1,actual)
		else:
			var body = wire.encode_message(test[1],test[2])
			original.ingest(code,body,1,peers)
			native.packet(code,wire.decode_message(test[1],body,[]),1)
		assert(peers == actual)
		var expected := original.snapshot()
		var result = native.snapshot()
		if expected:
			assert(expected.tip.is_empty() == (result.tip==0))
			expected.erase("tip")
			result.erase("tip")
			if not serial:
				result.invite.erase("serial")
			assert(expected.members.keys() == result.members.keys())
		assert(expected == result)
		if serial and code==50016 and test[2]=="9:3:b":
			assert(original.call("take_invite",2,1) == native.take_invite(2,1))
			assert(original.call("take_invite",2,2) == native.take_invite(2,2))
			assert(original.call("take_invite",3,2) == native.take_invite(3,2))
