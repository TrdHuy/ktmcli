extends RefCounted

static func run(root,chat):
	var ui = chat.new()
	root.add_child(ui)
	ui.show()
	ui.me = "Self"
	ui.layout(Vector2(2230,1080))
	var mini = ui.preview
	assert(mini.launcher.get_global_rect().get_center().is_equal_approx(Vector2(739,975.25)))
	assert(mini.background.get_global_rect().size==Vector2(602,132))
	assert(mini.scroll.position.is_equal_approx(mini.background.position+Vector2(22.63356,9.0784)))
	var texture := GradientTexture1D.new()
	mini.artwork({"Background_Chat":texture,"Icon_chat":texture})
	assert(mini.launcher.icon==texture and mini.launcher.text.is_empty() and mini.background.texture==texture)
	mini.artwork({})
	assert(not mini.launcher.icon and mini.launcher.text=="Chat")
	ui.layout(Vector2(1280,720))
	assert(mini.launcher.get_global_rect().get_center().distance_to(Vector2(424,660))<1)
	for i in 24:
		ui.append({1:"Peer",3:str(i),4:5})
	assert(mini.rows.size()==20 and mini.contents.get_child_count()==20)
	assert(mini.rows[0].get_parsed_text()=="[Lân cận] Peer: 4")
	assert(mini.rows[-1].get_parsed_text()=="[Lân cận] Peer: 23")
	ui.append({1:"Peer",2:"Other",3:"Hidden",4:7})
	assert(mini.text=="[Lân cận] Peer: 23")
	var item := {1:41,2:8}
	var raw := '<link="ITEM_41">Quà</link> <link="GoTo_1_17_18">A</link> <link="VoiceChat_12">B</link>'
	ui.append({1:"Peer",3:raw,4:5,5:[item]})
	var row = mini.rows[-1]
	var targets = ui.bindings(raw,[item],true)
	assert(not targets.has("SelectRole"))
	assert(targets.VoiceChat_12.voice.is_empty())
	assert(not ui.bindings('<link="VoiceChat_a1">x</link>',[],true).has("VoiceChat_a1"))
	assert(ui.bindings(raw,[]).VoiceChat_12.voice=="12")
	assert(row.get_parsed_text()=="[Lân cận] Peer: Quà A B")
	for part in row.fragments(raw,targets):
		if part.has("meta") and not part.meta.id.begins_with("VoiceChat_"):
			row.meta_clicked.emit(part.meta)
	assert(ui.events.pop_front()=={"op":"inspect_item","row":item})
	assert(ui.events.pop_front()=={"op":"chat_route","map":1,"position":Vector2(17,18)})
	assert(not ui.panel.visible and ui.target.text.is_empty())
	mini.launcher.pressed.emit()
	assert(ui.panel.visible and ui.lines.get_parsed_text().ends_with("Quà A B"))
	ui.clicked([1,17,18])
	assert(ui.events.is_empty())
	ui.reset()
	assert(mini.rows.is_empty() and mini.contents.get_child_count()==0)
	assert(ui.lines.get_parsed_text().is_empty() and mini.scroll.scroll_vertical==0)
	ui.free()
	print("PASS mini chat anchors, 20-row FIFO, privacy, links, voice capture parity, shared route throttle and clear")
