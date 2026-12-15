extends RefCounted

static func run(Sender,Service,codec,Crystals,Wire,Packet):
	var sender = Sender.new()
	var service = Service.new()
	service.driver.free()
	service.driver = sender
	sender.role_id = 87
	sender.active = true
	settings(service,sender,codec,Packet)
	windows(sender,codec,Crystals.new(),Wire)
	inputs(service,sender,codec,Packet,Wire)
	assert(not sender.frames)
	service.free()
	sender.free()
	print("PASS custom window routes, submissions, settings and travel packets")

static func settings(service,sender,codec,Packet):
	var text := "75|50|3|0|0|1|1|0|1|1|1|0|1|0|2"
	var config:Dictionary = sender.preferences.defaults()
	config[1][15] = false
	service.perform("save_settings",{"text":text})
	service.perform("save_auto",{"values":config})
	assert(not sender.frames and not sender.character.has(52) and not sender.character.has(53))
	service.phase = "playing"
	service.perform("save_settings",{"text":text})
	assert(sender.character[53]==text and Packet.capture(sender,50014)==text.to_ascii_buffer())
	for panel in [true,false]:
		service.perform("save_auto",{"values":config,"from_panel":panel})
		var encoded:String = sender.character[52]
		assert(sender.frames.size()==(2 if panel else 1))
		for i in sender.frames.size():
			assert(Packet.capture(sender,50015)==encoded.to_ascii_buffer())
		sender.preferences.load_role(encoded)
		assert(not sender.preferences.needs_save and not sender.preferences.accepts() and sender.preferences.data==config)
	for npc in [false,true]:
		var item := -1 if npc else 212
		service.perform("travel",{"goal":88,"item":item,"use_npc":npc})
		var route = codec.decode("c2_g_auto_path_change_map",Packet.capture(sender,50038))
		assert(route=={1:88,2:item,3:npc})

static func windows(sender,codec,mixer,Wire):
	var closable := ["UIEnhance","UICrystalStoneSynthesis","UISplitEquipCrystalStones","UISplitCrystalStone"]
	var others := ["UISignetEnhance","UIGiftCode","UIEquipLevelUp","UIEquipRefineToFS"]
	for name in closable+others+["UIFamilyList","UICreateGuild","UICreateFamily","unknown"]:
		var args := [1000,25]
		sender.ingest(Wire.frame(50044,codec.encode("g2_c_open_ui",{1:name,2:args}))+Wire.frame(50045,name))
		if name in closable+others:
			assert(sender.windows.pop_front()=={"name":name,"open":true,"args":args})
		if name in closable:
			assert(sender.windows.pop_front()=={"name":name,"open":false})
		assert(sender.windows.is_empty())
	assert(sender.guild.pending=={"create":true} and sender.family.pending=={"mode":"create"})
	assert(Wire.sent(sender)==[50085,"87"])
	for name in ["UISplitEquipCrystalStones","UISplitCrystalStone"]:
		sender.ingest(Wire.frame(50044,codec.encode("g2_c_open_ui",{1:name,2:[5]})))
	assert(sender.windows.is_empty())
	for name in closable.slice(1)+["UIEquipRefineToFS"]:
		var window := {"name":name,"open":true}
		assert(mixer.accepts_window(window,false,false))
		assert(mixer.configure(name,[5,25],{},{}))
		var guarded:bool = name in ["UICrystalStoneSynthesis","UISplitEquipCrystalStones"]
		assert(mixer.accepts_window(window,true,false)==guarded)
		assert(mixer.accepts_window(window,false,true)!=guarded)
		for other in closable:
			assert(mixer.accepts_window({"name":other,"open":false},true,false)==(name==other))

static func inputs(service,sender,codec,Packet,Wire):
	service.perform("submission",{"command":252,"code":"Quà"})
	assert(Wire.sent(sender)==[252,"87:Quà"])
	for gear in [false,true]:
		var code := 50079 if gear else 50078
		var kind := "input_equip_and_materials" if gear else "input_items"
		var row := {1:"A",2:"B",3:"C",4:false if gear else "T",5:"T"}
		sender.ingest(Wire.frame(code,codec.encode("g2_c_"+kind,row)))
		assert(sender.windows.pop_front()=={"name":"submission","open":true,"command":code,
			"title":"A","message":"B","detail":"C","required":not gear,"tag":"T"})
		service.perform("submission",{"command":code,"gear":{1:7,2:12},"rows":[{1:8,2:18,9:3}],"tag":"T"})
		var reply = codec.decode("c2_g_"+kind,Packet.capture(sender,code))
		var items = reply[2 if gear else 1]
		assert(items.size()==1 and items[0][1]==8 and items[0][9]==3 and reply[3 if gear else 2]=="T")
		if gear:
			assert(reply[1][1]==7 and reply[1][2]==12)
