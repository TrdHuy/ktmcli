extends RefCounted

static func run(root,menu,session,codec):
	var panel = menu.new()
	var driver = session.new()
	root.add_child(panel)
	panel.show()
	panel.layout(Vector2(1280,720))
	var face = panel.target
	var schools := {"5":{"Name":"Earth","Elemental":5},"0":{"Name":"None","Elemental":5}}
	var portraits := {"17":{"SpriteName":"old"},"18":{"SpriteName":"new"}}
	var elements := {5:{"name":"Earth","icons":["small","normal","large"]}}
	var art := {}
	for key in ["Avarta_ClassKhac","Background_name","Background_HP","Background_TheLuc","old","new","normal","large"]:
		art[key] = ImageTexture.create_from_image(Image.create(20,20,false,Image.FORMAT_RGBA8))
	var a := {2:75,3:"Other",5:5,7:60,11:14,12:28,25:17}
	var b := {2:82,3:"Bot",5:0,7:44,11:1,12:0,25:18}
	driver.receive_player(110,codec.encode("role_data_mini",a))
	driver.receive_player(50073,codec.encode("role_data_mini",b))
	assert(face.display(75,driver.peers,driver.bots,schools,portraits,elements,art,true,true)==75)
	assert(face.visible and not face.bot and not face.avatar.disabled and face.title.text=="Other")
	assert(face.icon.texture==art.old and face.element.texture==art.normal and face.school.text=="Earth")
	assert(face.bar.value==0.5 and face.health.text=="14/28" and face.level.text=="60")
	assert(face.avatar.get_global_rect().has_point(Vector2(892,446)*1280/2230))
	assert(not face.avatar.get_global_rect().has_point(face.health.get_global_rect().get_center()))
	assert(face.bar.fill_mode==ProgressBar.FILL_END_TO_BEGIN and face.border.texture==art.Avarta_ClassKhac)
	face.avatar.button_down.emit()
	driver.peers[75][16] = 0
	driver.peers[75][24] = 18
	face.display(75,driver.peers,driver.bots,schools,portraits,elements,art,false,true)
	assert(face.health.text=="0/28" and face.bar.value==0 and face.icon.texture==art.new)
	face.avatar.pressed.emit()
	assert(panel.events.pop_front()=={"op":"people","action":"browse","role":75})
	face.avatar.button_down.emit()
	face.display(82,driver.peers,driver.bots,schools,portraits,elements,art,false,true)
	face.avatar.pressed.emit()
	assert(face.bot and face.avatar.disabled and panel.events.is_empty())
	assert(face.title.text=="Bot" and face.level.text=="44" and face.school.text=="None")
	assert(face.bar.value==0 and face.health.text=="1/0" and not face.element.visible)
	driver.receive_player(50074,"82:0".to_utf8_buffer())
	assert(not driver.bots.has(82))
	driver.receive_player(110,codec.encode("role_data_mini",b))
	assert(face.display(82,driver.peers,driver.bots,schools,portraits,elements,art,false,true)==82)
	assert(face.avatar.disabled and face.bot)
	assert(face.display(82,driver.peers,driver.bots,schools,portraits,elements,art,true,true)==0)
	assert(not face.visible and face.role==-1 and not face.icon.texture)
	face.display(75,driver.peers,driver.bots,schools,portraits,elements,art,true,true)
	face.avatar.button_down.emit()
	face.display(82,driver.peers,driver.bots,schools,portraits,elements,art,true,true)
	face.avatar.pressed.emit()
	assert(panel.events.is_empty() and not face.bot)
	face.avatar.button_down.emit()
	driver.receive_player(110,codec.encode("role_data_mini",b))
	face.display(82,driver.peers,driver.bots,schools,portraits,elements,art,true,true)
	face.avatar.pressed.emit()
	assert(panel.events.is_empty())
	driver.peers[82] = driver.peers[75]
	assert(face.display(82,driver.peers,driver.bots,schools,portraits,elements,art,true,true)==0)
	assert(not face.visible and face.source.is_empty() and face.health.text.is_empty())
	panel.free()
	driver.free()
	print("PASS role and bot faces, 110/50073/50074, element, HP, portrait updates and identity on release")
