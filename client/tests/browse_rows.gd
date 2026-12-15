extends RefCounted

static func check(ui,driver,codec):
	ui.show()
	ui.me = 9
	ui.choose("close",{})
	ui.choose("search",{})
	ui.name_input.text = "   \t  "
	ui.submit.pressed.emit()
	assert(not ui.footer.text.is_empty() and ui.events.is_empty())
	ui.name_input.text = "\u00a0 \t Leader \t  West  \u3000"
	ui.submit.pressed.emit()
	assert(ui.events.pop_front()=={"op":"people","action":"find","name":"Leader West"})
	var first := {2:9,3:"Own",5:77,7:17}
	var other := {2:74,3:"Peer",5:8,7:26,8:20,9:37,22:-1,24:5,25:92,36:"Guild",39:"Family"}
	var payload := PackedByteArray()
	for record in [first,other]:
		var raw:PackedByteArray = codec.encode("role_data_mini",record)
		payload.append_array(PackedByteArray([10,raw.size()]))
		payload.append_array(raw)
	driver.people_reply(50065,payload)
	ui.factions = {"8":{"Name":"Water","Elemental":3}}
	ui.receive(50065,driver.people.pop_front()[1])
	assert(ui.results.get_child_count()==2)
	var me = ui.results.get_child(0)
	var player = ui.results.get_child(1)
	assert(me.fields[1].text.is_empty() and player.fields[1].text=="Water")
	assert(player.fields[1].get_theme_color("font_color")==Color("8abdff"))
	assert(player.fields[2].text=="26" and player.fields[3].text=="ONLINE")
	me.button_pressed = true
	assert(not ui.commands.visible and ui.events.is_empty())
	player.button_pressed = true
	assert(not me.button_pressed and ui.commands.visible and not ui.scroll.visible)
	ui.search_button.pressed.emit()
	assert(ui.commands.visible and ui.results.get_child(1)==player)
	ui.receive(50065,{1:[other,first]})
	assert(ui.commands.visible and ui.selected_id==74 and ui.results.get_child_count()==2)
	ui.commands.get_child(1).get_child(1).pressed.emit()
	assert(ui.events.pop_front()=={"op":"people","action":"location","role":74})
	assert(ui.results.get_child_count()==2 and not ui.commands.visible)
	ui.names = {"5":{"Name":"Village"}}
	var textures := {}
	for key in ["old","new"]:
		textures[key] = ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	driver.people_reply(50066,codec.encode("role_data_mini",other))
	ui.receive(50066,driver.people.pop_front()[1],{"92":{"SpriteName":"old"}},textures)
	ui.receive(50065,{1:[]})
	assert(ui.results.get_child_count()==0)
	var report = ui.report
	assert(report.visible and report.caption.text=="Peer" and report.level.text=="Cấp 26")
	assert(report.faction.text=="Water" and report.guild.text.contains("Guild") and report.family.text.contains("Family"))
	assert(report.portrait.texture==textures.old and report.link.get_parsed_text()=="Village (20, 37)")
	report.avatar(12,{"SpriteName":"new"},textures)
	assert(report.portrait.texture==textures.old)
	report.avatar(74,{"SpriteName":"new"},textures)
	assert(report.portrait.texture==textures.new)
	report.link.meta_clicked.emit("GoToTarget")
	assert(ui.events.pop_front()=={"op":"chat_route","map":5,"position":Vector2(400,740)})
	other[24] = 7999
	ui.receive(50066,other)
	report.link.meta_clicked.emit("GoToTarget")
	assert(report.link.text=="Phụ bản" and ui.events.is_empty())
	report.close.pressed.emit()
	assert(not report.visible and ui.panel.visible)
	ui.choose("close",{})
	ui.receive(50066,other)
	assert(not report.visible and not ui.panel.visible)
	print("PASS player search normalization, selection, live portrait and location links")
