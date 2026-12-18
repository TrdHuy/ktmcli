extends RefCounted

static func run(root,chat,codec):
	var ui = chat.new()
	root.add_child(ui)
	ui.me = "Me"
	var body := '<link="ITEM_99"><color=#ffaa00>Đá</color></link> <link="GoTo_8_6_4">Vị trí</link> '
	body += '<link="VoiceChat_ID_42">Nghe</link> <link="ITEM_7">Sai</link> <link="ITEM_40">Áo</link>'
	var packet = codec.encode("sprite_chat",{1:"Peer",3:body,4:5,5:[{1:99,2:7},{1:40,2:100}]})
	var row = codec.decode("sprite_chat",packet,[3])
	ui.append(row)
	ui.open()
	assert(ui.lines.get_parsed_text()=="[Lân cận] Peer: Đá Vị trí Nghe Sai Áo")
	var red := Color("ff0000")
	var gold := Color("ffeb04")
	assert(ui.lines.spans("<color=red>Nhận <color=yellow>5</color> điểm</color>!")==[["Nhận ",red],["5",gold],[" điểm",red],["!",null]])
	assert(ui.lines.spans("a</color><b>b</b><color=#102030>c")==[["a",null],["b",null],["c",Color("102030")]])
	assert(ui.lines.spans("<color=red>a<color=gold>b</color>c")==[["a",red],["b",red],["c",red]])
	assert(ui.lines.spans("").is_empty() and ui.lines.spans("[color=red]")==[["[color=red]",null]])
	var parts = ui.lines.fragments(body,ui.bindings(body,row[5]))
	var links := []
	for part in parts:
		if part.has("meta"):
			links.append(part.meta)
	assert(links.size()==4 and links[0].label=="Đá" and parts[0].color==Color("ffaa00"))
	for meta in links:
		ui.lines.meta_clicked.emit(meta)
	assert(ui.events.pop_front()=={"op":"inspect_item","row":row[5][0]})
	assert(ui.events.pop_front()=={"op":"chat_route","map":8,"position":Vector2(6,4)})
	assert(ui.events.pop_front()=={"op":"voice_download","id":"ID_42"})
	assert(ui.events.pop_front()=={"op":"inspect_item","row":row[5][1]})
	assert(ui.events.is_empty())
	var role := '<link="SelectRole"><color=#ffee00>Guest</color></link>'
	ui.lines.meta_clicked.emit(ui.lines.fragments(role,ui.bindings(role,[]))[0].meta)
	assert(ui.target.text=="Guest" and ui.selected_channel==7)
	var missing := '<link="ITEM_99">Đá</link> <link="unknown">Test</link> [url=foo]fake[/url]'
	assert(ui.lines.fragments(missing,ui.bindings(missing,[]))==[{"label":"Đá Test [url=foo]fake[/url]","raw":missing}])
	assert(ui.lines.fragments(role,{})==[{"label":"Guest","raw":role}])
	var routes := '<link="GoTo_8_6_4">A</link><link="GoTo_1_2_3">B</link><link="GoTo_8_6_4">C</link>'
	var targets = ui.bindings(routes,[])
	assert(targets.has("GoTo_8_6_4") and not targets.has("GoTo_1_2_3"))
	assert(ui.lines.fragments(routes,targets)[2].meta.label=="C")
	var bad := '<link="GoTo_1_2_2147483648">A</link><link="ITEM_99">Đá</link>'
	assert(ui.lines.fragments(bad,ui.bindings(bad,row[5]))[0].label=="A")
	var plain = codec.decode("sprite_chat",codec.encode("sprite_chat",{1:"Peer",3:missing,4:5}),[3])
	ui.append(plain)
	assert(ui.lines.get_parsed_text().ends_with("Đá Test [url=foo]fake[/url]"))
	ui.free()
	print("PASS rich text, mixed chat links, DB item keys, per-message bindings, invalid map and unregistered text")
