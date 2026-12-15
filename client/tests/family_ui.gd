extends RefCounted

const SCHOOLS := {"7":{"Name":"School","Elemental":3}}
const MASTER := {1:9,8:33,39:1}

static func run(root,menu,service,codec):
	var view = menu.new()
	root.add_child(view)
	view.layout(Vector2(1280,720))
	var family = service.new()
	browse(view,family,codec)
	var data := {1:33,2:"Lotus",4:303,5:"Welcome",6:"Level 10",10:200050009,11:1,
		7:[{1:9,2:"Leader",3:7,4:1,5:25,7:1},{1:10,2:"Vice",4:2,5:38,7:0},{1:12,2:"Guest",4:0,5:90}],
		9:[{2:42,3:"First",4:7,6:13,7:74,8:621356420400000000},{2:58,3:"Second",4:0,6:15,7:79}]}
	family.receive(50092,codec.encode("family",data))
	view.receive(family.snapshot().merged({"rank":1,"role":9}),SCHOOLS)
	assert(view.summary.text.contains("Vice") and view.summary.text.contains("Leader"))
	assert(view.message.text.contains("2 Ức 5 Vạn 9") and view.message.text.contains("1/2"))
	assert(view.rows.item_count==3)
	var row = view.rows.buttons[0]
	assert(row.get_child(1).text=="School" and row.get_child(1).get_theme_color("font_color")==Color("8abdff"))
	assert(row.get_child(2).text=="25" and row.get_child(3).text=="Tộc trưởng")
	assert(row.get_child(4).text=="ONLINE" and row.get_child(4).get_theme_color("font_color")==Color.GREEN)
	assert(view.rows.buttons[1].get_child(4).get_theme_color("font_color")==Color.RED)
	edit(view,family,codec)
	requests(view,family)
	roles(view,family)
	view.free()

static func browse(view,family,codec):
	var tips := []
	view.receive({"mode":"create"})
	view.creator.text = "Á!"
	view.submit.pressed.emit()
	assert(family.request(view.events.pop_front(),9,0,tips)==[50082,"9:Á!"])
	view.cancel.pressed.emit()
	assert(not view.panel.visible)
	view.receive({"mode":"create"})
	assert(view.creator.text=="")
	view.close.pressed.emit()
	assert(not view.panel.visible)
	view.receive({"mode":"list","member":false,"rows":[]})
	assert(not view.submit.visible and view.message.text.is_empty())
	var payload := PackedByteArray()
	for i in [29,30]:
		codec.append_value(payload,1,"family_info",{1:i,2:"Lotus",3:"Chief",4:900,5:"Req%d"%i,7:i,8:"Guild"})
	family.receive(50085,payload)
	var state:Dictionary = family.snapshot().merged({"member":false})
	view.receive(state)
	var first = view.rows.buttons[0]
	assert(first.button_pressed and view.message.text=="Req29")
	assert(first.get_child(2).text=="29" and first.get_child(3).text=="900" and first.get_child(4).text=="Guild")
	view.submit.pressed.emit()
	assert(view.confirming and not view.rows.visible)
	view.cancel.pressed.emit()
	assert(not view.confirming and view.rows.visible and view.message.text=="Req29")
	view.rows.buttons[1].pressed.emit()
	assert(view.message.text=="Req30" and not first.button_pressed)
	view.submit.pressed.emit()
	assert(family.request(view.events.pop_front(),9,0,tips)==[] and tips[0].contains("đã đầy"))
	state.member = true
	view.receive(state)
	assert(not view.submit.visible)
	view.apply()
	assert(view.events.is_empty())
	print("PASS family name, cancel, list fields, default selection, requirement, full and existing membership")

static func edit(view,family,codec):
	for page in ["notice","condition"]:
		view.choose(page)
		assert(view.editor.text==("Welcome" if page=="notice" else "Level 10"))
		view.editor.text = "  \t "
		view.submit.pressed.emit()
		assert(view.events.is_empty() and view.message.text=="Chưa nhập tôn chỉ!")
		view.editor.text = "a".repeat(199)+"🙂"
		view.editor.enforce_limit()
		assert(view.editor.text.length()==199)
		view.editor.text = "   Hello  \t   world   "
		view.submit.pressed.emit()
		var packet:Array = family.manage(view.events.pop_front(),MASTER,[])
		assert(packet[0]==(50087 if page=="notice" else 50088))
		assert(codec.decode("change_slogen_family",packet[1])=={1:33,2:"Hello world"})
		assert(view.page==page and view.editor.visible)
		family.receive(packet[0],packet[1])
		if page=="notice":
			view.receive(family.snapshot().merged({"rank":1,"role":9}),SCHOOLS)
			assert(view.editor.visible and view.editor.text=="Hello world")
			view.editor.text = "  Hello   world"
			family.receive(packet[0],packet[1])
			view.receive(family.snapshot().merged({"rank":1,"role":9}),SCHOOLS)
			assert(view.editor.text=="Hello world")
		else:
			assert(family.snapshot().is_empty())
		view.cancel.pressed.emit()
		assert(view.page=="members" and view.message.text.contains("Hello world"))
	print("PASS family editors, normalization, UTF-16 limit, live 50087 and outbound-only 50088")

static func requests(view,family):
	view.choose("requests")
	assert(view.selected[2]==42 and view.rows.item_count==2)
	var row = view.rows.buttons[0]
	assert(row.get_child(4).text=="12:34 - 01/01/1970")
	assert(row.get_child(1).text=="School" and row.get_child(3).text=="74")
	view.choose("admit")
	view.cancel.pressed.emit()
	assert(view.page=="requests" and view.selected[2]==42 and not view.events)
	view.rows.buttons[1].pressed.emit()
	view.choose("deny")
	view.apply()
	assert(family.manage(view.events.pop_front(),MASTER,[])==[50090,"58:0:33"])
	assert(view.controls.get_child(0).disabled and view.controls.get_child(1).disabled)
	view.choose("deny")
	view.apply()
	assert(view.events.is_empty())
	family.receive(50090,"100:58".to_utf8_buffer())
	view.receive(family.snapshot().merged({"rank":1,"role":9}),SCHOOLS)
	assert(view.selected[2]==42 and not view.controls.get_child(0).disabled)
	view.choose("admit")
	view.apply()
	assert(family.manage(view.events.pop_front(),MASTER,[])==[50090,"42:1:33"])
	assert(view.page=="requests" and view.controls.get_child_count()==0)
	family.receive(50090,"200:42:First:7:0:13:74:1".to_utf8_buffer())
	view.receive(family.snapshot().merged({"rank":1,"role":9}),SCHOOLS)
	assert(view.rows.item_count==0 and view.selected.is_empty())
	view.cancel.pressed.emit()
	assert(view.rows.item_count==4 and view.rows.buttons[3].get_child(0).text=="First")
	family.receive(50090,"200:42:First:7:0:15:74:1".to_utf8_buffer())
	view.receive(family.snapshot().merged({"rank":1,"role":9}),SCHOOLS)
	assert(view.rows.item_count==4 and view.rows.buttons[3].get_child(2).text=="15")
	print("PASS dated requests, confirmation cancel, reject lock, accept hide and server roster refresh")

static func roles(view,family):
	view.select(0)
	view.choose("ranks")
	assert(view.page=="members")
	view.select(2)
	view.choose("ranks")
	assert(view.controls.get_child_count()==3)
	assert(view.controls.get_child(0).text=="Tộc trưởng" and view.controls.get_child(1).text=="Tộc phó")
	view.controls.get_child(1).pressed.emit()
	assert(view.controls.get_child_count()==0 and view.events.is_empty())
	view.submit.pressed.emit()
	assert(family.manage(view.events.pop_front(),MASTER,[])==[50089,"12:2"])
	view.receive({"mode":"roster","data":family.roster,"rank":2,"role":10},SCHOOLS)
	view.select(0)
	view.choose("ranks")
	assert(view.controls.get_child_count()==1 and view.controls.get_child(0).text=="Thành viên")
	view.choose("appoint",2)
	assert(view.page=="ranks")
	view.cancel.pressed.emit()
	view.receive({"mode":"roster","data":family.roster,"rank":0,"role":12},SCHOOLS)
	assert(view.controls.get_child_count()==1 and view.controls.get_child(0).text=="Rời tộc")
	view.choose("notice")
	assert(not view.editor.visible)
	view.close.pressed.emit()
	assert(view.events.pop_front()=={"op":"family","action":"close"} and not view.panel.visible)
	print("PASS family rank names, master and vice choices, confirmation, member restrictions and close")
