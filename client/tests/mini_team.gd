extends RefCounted

static func check(ui,team,model):
	ui.reset()
	ui.me = 9
	ui.show()
	ui.layout(Vector2(1280,720))
	var mini = ui.mini
	assert(not ui.mini_active(0,false) and mini.quests.button_pressed)
	assert(mini.collapse.visible and not mini.expand.visible and mini.tab.visible)
	mini.collapse.pressed.emit()
	assert(not mini.collapse.visible and not mini.expand.visible)
	mini._process(0.1)
	assert(not ui.mini_active(0,false) and is_equal_approx(mini.shift,-261.0))
	mini._process(0.11)
	assert(ui.mini_active(0,false) and not mini.quests.visible and mini.expand.visible)
	assert(mini.shift==-522.0 and mini.expand.get_global_rect().has_point(Vector2(110,312)/1.5))
	mini.expand.pressed.emit()
	mini._process(0.2)
	assert(not ui.mini_active(0,false) and mini.shift==0 and mini.quests.button_pressed)
	mini.tab.button_pressed = true
	assert(ui.mini_active(0,false) and mini.manage.visible and not mini.quests.button_pressed)
	mini.quests.button_pressed = true
	assert(not ui.mini_active(0,false) and not mini.manage.visible)
	var leader := {2:75,3:"One",7:18,11:-1,12:-1,5:1,25:4}
	var player := {2:9,3:"Two",7:12,11:35,12:85}
	var schools := {"1":{"Name":"A","Elemental":1},"2":{"Name":"B","Elemental":3}}
	var portraits := {"4":{"SpriteName":"face"}}
	var textures := {"face":GradientTexture1D.new()}
	team.ingest(50018,model.encode("team_info",{1:4,2:75,3:[leader,player]}),9)
	ui.receive(team.snapshot(),schools,portraits,textures)
	assert(not ui.mini_active(0,false) and mini.tab.visible)
	mini.tab.button_pressed = true
	assert(ui.mini_active(12,false) and mini.position.is_equal_approx(Vector2(12,360-120*mini.scale.y)))
	assert(mini.roster.get_child_count()==2 and mini.manage.visible)
	mini.collapse.pressed.emit()
	mini._process(0.1)
	assert(ui.mini_active(12,false) and mini.position.is_equal_approx(Vector2(12-261*mini.scale.x,360-120*mini.scale.y)))
	assert(not ui.mini_active(12,true) and not mini.expand.visible)
	assert(ui.mini_active(12,false) and mini.expand.visible and not mini.frame.visible)
	mini.expand.pressed.emit()
	mini._process(0.2)
	assert(ui.mini_active(12,false) and mini.visible and mini.tab.button_pressed)
	var row:Dictionary = mini.rows[75]
	assert(row.star.visible and not row.more.disabled and mini.rows[9].more.disabled)
	assert(row.caption.text=="Không rõ" and row.hp.value==1.0)
	assert(row.face.texture==textures.face and row.title.text=="One" and row.level.text=="18")
	assert(row.school.text=="A" and row.school.get_theme_color("font_color")==Color("ffff1a"))

	mini.rows[9].more.pressed.emit()
	row.more.pressed.emit()
	assert(mini.detail.id==75 and mini.detail.member.hp==-1 and ui.events.is_empty())
	assert(not ui.mini_active(0,true) and not mini.tab.visible)
	assert(ui.mini_active(0,false))
	mini.manage.pressed.emit()
	assert(not ui.panel.visible and ui.events.pop_front()=={"op":"team","action":"info","other":-1})
	assert(team.request("info",-1,4)==[50020,""])
	team.ingest(50020,model.encode("team_info",{1:4,2:75,3:[leader,player]}),9)
	ui.receive(team.snapshot(),schools,portraits,textures)
	assert(ui.panel.visible and not ui.mini_active(0,false))
	ui.choose("close",-1)
	assert(ui.mini_active(0,false))
	var attrs = model.encode("team_member_attributes",{1:75,2:5,3:80,4:70,5:28,6:88,7:3,8:2})
	team.ingest(50023,PackedByteArray([10,attrs.size()])+attrs,9)
	ui.receive(team.snapshot(),schools,portraits,textures)
	assert(row.card==mini.rows[75].card and row.caption.text=="28/88")
	# An unknown portrait in 50023 keeps the previous sprite. A later
	# 50055 targets just that role, even on a repeated frame snapshot.
	assert(is_equal_approx(row.hp.value,28.0/88) and row.face.texture==textures.face)
	portraits["6"] = {"SpriteName":"next"}
	textures.next = GradientTexture1D.new()
	mini.portrait(75,6,portraits,textures)
	team.ingest(50023,PackedByteArray([10,attrs.size()])+attrs,9)
	ui.receive(team.snapshot(),schools,portraits,textures)
	assert(row.face.texture==textures.next and mini.rows[9].face.texture==null)
	assert(row.school.text=="B" and row.school.get_theme_color("font_color")==Color("8abdff"))
	row.more.pressed.emit()
	assert(mini.detail.id==75 and mini.detail.member.hp==28)
	team.ingest(50022,"9:Two".to_utf8_buffer(),9)
	ui.receive(team.snapshot())
	assert(mini.roster.get_child(0)==mini.rows[9].card and mini.rows[9].star.visible and not row.star.visible)
	team.ingest(50024,model.encode("team_member_changed",{1:32,7:1,8:"Three"}),9)
	ui.receive(team.snapshot())
	assert(mini.rows[32].caption.text=="0/0" and mini.rows[32].hp.value==0)
	team.ingest(50021,model.encode("team_member_changed",{1:32,7:0,8:"Three"}),9)
	ui.receive(team.snapshot())
	assert(not mini.rows.has(32) and mini.roster.get_child_count()==2)
	team.ingest(50025,PackedByteArray(),9)
	ui.receive(team.snapshot())
	assert(mini.rows.is_empty() and ui.mini_active(0,false) and mini.manage.visible)
	ui.reset()
	assert(not ui.mini_active(0,false) and mini.quests.button_pressed and mini.shift==0)
	print("PASS mini frame tabs, slide, board interruption, and reset")
	print("PASS mini team join, vitals, portraits, factions, leader, actions and leave")
