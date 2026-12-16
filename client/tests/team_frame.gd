extends RefCounted

static func run(root,menu,service,codec,model):
	var ui = menu.new()
	var team = service.new()
	root.add_child(ui)
	ui.show()
	ui.layout(Vector2(1280,720))
	ui.me = 9
	ui.launcher.pressed.emit()
	assert(not ui.panel.visible and ui.events.pop_front()=={"op":"team","action":"info","other":-1})
	team.ingest(50020,codec.encode("team_info",{1:-1,2:-1}),9)
	ui.receive(team.snapshot())
	assert(ui.panel.visible and ui.controls.create.visible and not ui.controls.leave.visible)
	assert(ui.roster.get_child_count()==6 and ui.members.visible and not ui.requests.visible)
	for cell in ui.roster.get_children():
		assert(cell.disabled and cell.plus.visible and not cell.preview.visible)
	ui.controls.create.pressed.emit()
	assert(ui.events.pop_front().action=="create")
	var session := {"local_id":9,"name":"Me","vitals":{"level":21},"faction":4,"honor":1,
		"prestige":0,"wealth":10,"goods":[{2:16,3:1},{2:17,3:101}]}
	var visuals := {"parts":{"MaleArmor":{"0":"Default","2":"Male"},"FemaleArmor":{"1":"Female"},
		"MaleWeapon":{"0":"None"},"MaleHead":{"0":"Head"},"FemaleWeapon":{"2":"W"}}}
	var items := {"16":{"ResMale":2,"ResFemale":1},"17":{"ResFemale":2}}
	var maps := {"1":{"Name":"Start"},"2":{"Name":"Next"}}
	var schools := {"4":{"Name":"A","Elemental":3},"2":{"Name":"B","Elemental":4}}
	var icon := GradientTexture1D.new()
	var images := {"team_Icon_Doitruong":icon,"team_Icon_Plus":icon,"team_Background":icon,
		"team_Btn_ThanhVien_Active":icon,"team_Input_Class_Active":icon}
	team.ingest(50017,"7".to_utf8_buffer(),9)
	team.members[9] = {"name":"Me","faction":4,"level":21,"portrait":1,"hp":15,"max_hp":25,"map":1}
	var cards = model.build(team.roster(),session,visuals,items,false,0)
	assert(cards[9].skin.Armor=="Male" and model.build(team.roster(),session,visuals,items,true,0)[9].skin.Armor=="Default")
	ui.receive(team.snapshot(),schools,{},images,maps,cards)
	var first = ui.roster.get_child(0)
	assert(ui.art.texture==icon and ui.tabs[0].alternate_image==icon and first.captain.texture==icon)
	assert(first.get_theme_stylebox("normal").texture==icon)
	ui.tabs[1].button_pressed = true
	assert(ui.requests.visible and not ui.members.visible)
	ui.tabs[0].button_pressed = true
	assert(ui.members.visible and not ui.requests.visible)
	assert(first.role==9 and ui.selected==9 and first.button_pressed and not ui.controls.promote.visible)
	assert(not first.disabled and first.captain.visible and first.area.text=="Start" and first.title.text=="Me")
	assert(first.faction.get_theme_color("font_color")==Color("8abdff") and first.preview.skin.Armor=="Male")
	ui.controls.close.pressed.emit()
	assert(ui.events.pop_front().action=="close")
	team.dismiss()
	assert(not ui.panel.visible and first.disabled and first.preview.skin.is_empty())
	var peer := {2:75,3:"Peer",4:1,5:4,7:22,15:16,16:17,17:2,18:10,19:15,24:2,26:3}
	var local := {2:9,3:"Me",5:4,7:21,24:1}
	team.ingest(50020,codec.encode("team_info",{1:7,2:9,3:[local,peer]}),9)
	cards = model.build(team.roster(),session,visuals,items,false,0)
	ui.receive(team.snapshot(),schools,{},images,maps,cards)
	var second = ui.roster.get_child(1)
	assert(ui.display_order==[9,75] and first.captain.visible and not second.captain.visible)
	assert(second.button_pressed and ui.selected==-1 and not ui.controls.kick.visible)
	ui.controls.kick.pressed.emit()
	assert(ui.events.is_empty())
	assert(second.level.text=="Cấp: 22" and not second.preview.male and second.preview.skin.Weapon=="W")
	assert(second.preview.skin.Armor=="Female" and team.roster()[75].series==3)
	second.pressed.emit()
	assert(ui.controls.kick.visible and ui.controls.promote.visible)
	for op in ["promote","kick"]:
		ui.controls[op].pressed.emit()
		assert(ui.events.pop_front()=={"op":"team","action":op,"other":75})
	second.preview.animate([[[0,icon,[0,0,1,1,0,0]]]])
	assert(second.preview.frames.size()==1)
	var stats = codec.encode("team_member_attributes",{1:75,2:1,5:24,6:45,7:13,8:2})
	team.ingest(50023,PackedByteArray([10,stats.size()])+stats,9)
	ui.receive(team.snapshot(),schools,{},images,maps,cards)
	assert(second.area.text=="Start" and second.faction.text=="B" and ui.selected==75 and second.preview.frames)
	ui.tabs[1].pressed.emit()
	assert(not ui.members.visible and ui.requests.visible and ui.controls.leave.visible)
	team.ingest(50027,codec.encode("role_data_mini",{2:27,3:"Wait",7:5}),9)
	ui.receive(team.snapshot(),schools,{},images,maps,cards)
	assert(ui.list.get_child_count()==1)
	team.ingest(50022,"75:Peer".to_utf8_buffer(),9)
	ui.receive(team.snapshot(),schools,{},images,maps,cards)
	assert(ui.list.get_child_count()==0 and team.applicants.is_empty())
	assert(first.role==75 and first.captain.visible and ui.selected==75 and not ui.controls.kick.visible)
	assert(first.preview.model_id==75 and first.preview.waiting_for_pose)
	assert(second.preview.model_id==9 and not second.preview.frames)
	ui.controls.promote.pressed.emit()
	assert(ui.events.is_empty())
	ui.tabs[0].pressed.emit()
	for n in range(10,14):
		team.ingest(50024,codec.encode("team_member_changed",{1:n,7:1,8:"New",12:16,13:17,14:5,15:12,16:2}),9)
		ui.receive(team.snapshot(),schools,{},images,maps,model.build(team.roster(),session,visuals,items,false,0))
	var last = ui.roster.get_child(5)
	assert(last.role==13 and last.preview.skin.Armor=="Male" and ui.selected==13)
	assert(team.members[13].outfit=={1:16,3:17,0:12,15:2} and team.members[13].forge==5)
	team.ingest(50024,codec.encode("team_member_changed",{1:37,7:1,8:"Extra"}),9)
	var overflow = team.snapshot()
	ui.receive(overflow,schools,{},images,maps,model.build(team.roster(),session,visuals,items,false,0))
	assert(overflow.tip.contains("nhóm đã đầy") and ui.display_order.size()==6 and not ui.display_order.has(37))
	team.ingest(50024,codec.encode("team_member_changed",{1:37,7:0,8:"Extra"}),9)
	ui.receive(team.snapshot(),schools,{},images,maps,model.build(team.roster(),session,visuals,items,false,0))
	team.ingest(50024,codec.encode("team_member_changed",{1:10,7:0,8:"New"}),9)
	ui.receive(team.snapshot(),schools,{},images,maps,model.build(team.roster(),session,visuals,items,false,0))
	assert(ui.display_order==[75,9,11,12,13] and last.disabled and last.preview.skin.is_empty())
	assert(ui.selected==75 and first.button_pressed)
	ui.controls.leave.pressed.emit()
	assert(ui.events.pop_front().action=="leave")
	team.ingest(50025,"9".to_utf8_buffer(),9)
	ui.receive(team.snapshot())
	assert(ui.panel.visible and ui.controls.create.visible and ui.display_order.is_empty())
	ui.free()
	print("PASS team tabs, six standing previews, appearance, captain, map, attributes, permissions and leave")
