extends RefCounted

static func frame(command:int,body:PackedByteArray) -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(6)
	packet.append_array(body)
	packet.encode_u32(0,packet.size()-4)
	packet.encode_u16(4,command)
	return packet

static func capture(sender,command:int) -> PackedByteArray:
	var packet:PackedByteArray = sender.frames.pop_front()
	for i in packet.size():
		packet[i] ^= 0x8c
	assert(packet.decode_u16(4)==command and packet.decode_u32(0)==packet.size()-4)
	return packet.slice(11)

static func run(root,Sender,codec,Forge,Face,Field,Spells):
	var sender = Sender.new()
	var order := {"command":50047,"item":91,"stones":[305,108],"recipe":142,"product":1102,"kind":1,"currency":2}
	assert(not sender.forge(order) and not sender.frames)
	sender.active = true
	sender.role_id = 8
	sender.character = {1:8,4:3,45:2,30:"24|29|-1|-1|-1|-1|-1|-1|-1|-1",31:"102_1"}
	var cases := {
		50047:["equip_enhance",{1:91,2:[305,108],3:2}],
		50048:["crystal_stone_compose",{1:[305,108],2:2}],
		50075:["signet_enhance",{1:91,2:[305,108],3:1}],
		50137:["g2_c_equip_refine",{1:91,2:142,3:[305,108],4:1102}]
	}
	for command in cases:
		order.command = command
		assert(sender.forge(order))
		assert(codec.decode(cases[command][0],capture(sender,command))==cases[command][1])
	order.command = 50049
	for value in [-1,-2,0,1]:
		order.currency = value
		assert(sender.forge(order))
		assert(codec.decode("crystal_stone_split",capture(sender,50049))=={1:91,2:value})
	order.command = 50138
	assert(sender.forge(order) and capture(sender,50138).get_string_from_ascii()=="91")
	for body in ["-1","","bad","2147483648"]:
		assert(not Forge.result(50047,body.to_ascii_buffer()))
	assert(not Forge.result(50046,"1".to_ascii_buffer()))
	sender.ingest(frame(50047,"0".to_ascii_buffer())+frame(50075,"0".to_ascii_buffer())+
		frame(50049,"1".to_ascii_buffer())+frame(50137,PackedByteArray())+frame(50138,PackedByteArray()))
	var replies:Array = sender.forge_results
	assert(replies.size()==4 and replies[0].command==50047 and replies[0].clear and not replies[0].effect)
	assert(replies[1].refresh and replies[1].remove_source and replies[2].close and replies[3].clear)
	var face = Face.new()
	root.add_child(face)
	sender.receive_player(110,codec.encode("role_data_mini",{2:9,3:"A",5:2,7:50,11:6,12:10}))
	var schools := {"2":{"Name":"Old"},"5":{"Name":"New"}}
	assert(face.display(9,sender.peers,{},schools,{},{},{},true,true)==9 and face.school.text=="Old")
	sender.hotkeys.change({"keys":sender.character[30],"aura":sender.character[31]},sender.character,0)
	# NotifyRoleFace uses the cached peer, even when the packet includes a different school.
	var remote:PackedByteArray = codec.encode("role_faction_changed",{1:9,2:5,3:1})
	sender.ingest(frame(50003,remote))
	assert(sender.hotkeys.pending.size()==2 and sender.character[4]==3 and sender.character[31]=="102_1")
	assert(face.display(9,sender.peers,{},schools,{},{},{},false,true)==9 and face.school.text=="Old")
	sender.peers[9][4] = 5
	assert(face.display(9,sender.peers,{},schools,{},{},{},false,true)==9 and face.school.text=="New")
	var local:PackedByteArray = codec.encode("role_faction_changed",{1:8,2:5,3:1})
	sender.ingest(frame(50003,local))
	assert(sender.character[4]==5 and sender.character[45]==1 and not sender.hotkeys.due(sender.character,1000))
	var field = Field.new()
	root.add_child(field)
	field.spells = Spells.new({"skills":{"1":{"WeaponLimit":11}}})
	field.shortcuts = sender.character[30]
	field.refresh_shortcuts()
	assert(field.bar==[1,-1,-1,-1,-1,-1,-1,-1,-1,-1] and not field.quick_aura(sender.character[31]))
	assert(sender.frames.is_empty())
	field.free()
	face.free()
	sender.free()
	print("PASS forge commands, empty replies, cached peer school, local route, skill and aura reset")
