extends RefCounted

static func press(ui,section:int,index:int):
	ui.commands.get_child(section).get_child(index).pressed.emit()

static func check(ui,driver,codec):
	ui.me = 9
	ui.factions = {"8":{"Name":"Water","Elemental":3}}
	var row := {2:75,3:"Peer",5:8,7:26,22:-1,24:5,25:92,36:"Guild"}
	var peer := row.merged({30:345,38:5,41:1})
	driver.receive_player(110,codec.encode("role_data_mini",peer))
	var role:Dictionary = driver.peers[75]
	var textures := {}
	for key in ["old","new"]:
		textures[key] = ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	ui.contacts = [{2:75}]
	ui.team_id = -1
	ui.receive(50065,{1:[row]},{"92":{"SpriteName":"old"}},textures)
	var player = ui.results.get_child(0)
	for i in 3:
		player.button_pressed = true
		assert(ui.commands.visible and ui.commands.get_child(1).get_child_count()==2)
		assert(ui.commands.get_child(2).get_child_count()==3 and ui.commands.get_child_count()==4)
		assert(ui.face.texture==textures.old and ui.commands.get_child(0).get_child(3).text=="Guild")
		ui.avatar(75,{"SpriteName":"new"},textures)
		assert(ui.face.texture==textures.new)
		press(ui,2,i)
		assert(ui.events.is_empty() and ui.footer.text.contains("đã tồn tại") and ui.scroll.visible)
	ui.contacts = [{2:76}]
	for i in 2:
		player.button_pressed = true
		press(ui,2,i)
		assert(driver.friends.request(ui.events.pop_front(),9)==[143,"-1:75:Peer:%d"%(i+1)])
	player.button_pressed = true
	press(ui,1,0)
	assert(ui.events.pop_front()=={"op":"whisper","name":"Peer"} and ui.panel.visible)
	ui.team_id = 4
	for id in [10,9]:
		ui.leader = id
		player.button_pressed = true
		press(ui,1,2)
		if id==9:
			assert(ui.events.pop_front()=={"op":"team","action":"invite","other":75})
		assert(ui.events.is_empty())
	ui.choose("close",{})
	ui.other({})
	ui.other({1:9})
	assert(not ui.panel.visible)
	ui.team_id = -1
	ui.contacts = [{2:75}]
	ui.affiliation = [2,1,0,0]
	ui.other(role)
	ui.commands.get_child(4).pressed.emit()
	assert(not ui.panel.visible and ui.events.is_empty())
	for item in [[1,0,{"op":"people","action":"equipment","role":75}],
			[1,1,{"op":"whisper","name":"Peer"}],[2,0,{"op":"duel","role":75}],
			[2,1,{"op":"fight","role":75,"name":"Peer","points":345}],
			[2,2,{"op":"trade","action":1,"role":75}],
			[2,3,{"op":"friends","action":"ask","role":75}]]:
		ui.other(role,{"92":{"SpriteName":"old"}},textures)
		assert(ui.face.texture==textures.old and ui.commands.get_child(0).get_child(2).text=="Water")
		assert(ui.commands.get_child(1).get_child_count()==2 and ui.commands.get_child(2).get_child_count()==4)
		press(ui,item[0],item[1])
		assert(not ui.panel.visible and ui.events.pop_front()==item[2])
	ui.other(role)
	ui.commands.get_child(3).pressed.emit()
	assert(ui.events.pop_front()=={"op":"guild","action":"recruit","id":75,"guild":0})
	ui.affiliation = [0,0,5,1]
	role.merge({6:7,38:1,34:4},true)
	ui.other(role)
	ui.commands.get_child(3).pressed.emit()
	assert(ui.events.pop_front()=={"op":"guild","action":"apply","id":75,"guild":7})
	ui.other(role)
	press(ui,1,2)
	assert(ui.events.pop_front()=={"op":"team","action":"request","other":75})
	print("PASS search and local target actions, repeat selection, contacts, team and guild checks")
