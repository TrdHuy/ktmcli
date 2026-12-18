extends RefCounted

static func run(root,menu,contacts,codec):
	var ui = menu.new()
	root.add_child(ui)
	ui.show()
	ui.layout(Vector2(1280,720))
	var book = contacts.new()
	ui.launch.pressed.emit()
	assert(book.request(ui.events.pop_front(),9)==[142,"9"])
	var encoded = codec.encode("friend_data",{1:6,2:75,3:"Leader",4:18,5:7,6:1,14:2})
	book.receive(142,PackedByteArray([10,encoded.size()])+encoded,9)
	var image := ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
	var next := ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	var factions := {"7":{"Name":"School","Elemental":3}}
	ui.receive(book.snapshot(),factions,{"2":{"SpriteName":"a"},"3":{"SpriteName":"b"}},{"a":image,"b":next})
	var entry = ui.lines.get_child(0).get_child(0)
	assert(entry.role==75 and entry.title.text=="Leader" and entry.face.texture==image)
	assert(entry.school.text=="School" and entry.school.get_theme_color("font_color")==Color("8abdff"))
	assert(entry.level.text=="18" and entry.status.text=="[ONL]" and entry.status.get_theme_color("font_color")==Color.GREEN)
	ui.portrait(76,3)
	assert(entry.face.texture==image)
	ui.portrait(75,3)
	assert(entry.face.texture==next)
	entry.pressed.emit()
	ui.popup.info.pressed.emit()
	ui.dispatch(ui.popup.events.pop_front())
	assert(ui.panel.visible and not ui.popup.visible)
	assert(ui.events.pop_front()=={"op":"people","action":"info","role":75})
	entry.pressed.emit()
	ui.popup.remove.pressed.emit()
	assert(book.request(ui.popup.events.pop_front(),9)==[144,"6:9"])
	entry.display({2:75,6:0},{},null)
	assert(entry.status.text=="[OFF]" and entry.status.get_theme_color("font_color")==Color.RED)
	entry.display({},{},image)
	assert(not entry.face.texture and entry.role==-1 and not entry.title.text and not entry.status.text and not entry.school.text and not entry.level.text)
	invitations(ui,book,codec,factions)
	pages(ui)
	controls(ui,image,next)
	reopen(ui)
	ui.free()
	print("PASS contact ID, role portrait, faction, online state, 142 list, 50099 selection and 144 removal")

static func invitations(ui,book,codec,factions):
	ui.select(1)
	ui.select(3)
	var pending = ui.pending
	assert(pending.visible and ui.kind==1 and ui.heading.text=="0/0")
	for button in [pending.accept,pending.reject]:
		button.pressed.emit()
		assert(ui.events.is_empty() and pending.warning.text=="Hãy chọn một người chơi trong danh sách chờ!")
	for role in range(22,31):
		var guest = codec.encode("role_data_mini",{2:role,3:"Role%d"%role,5:7,7:18})
		book.receive(146,guest,9)
		ui.receive(book.snapshot(),factions)
		book.receive(146,guest,9)
		assert(book.snapshot().is_empty())
	assert(pending.list.get_child_count()==9 and pending.selected[2]==22)
	var first = pending.list.get_child(0)
	assert(first.button_pressed and first.get_child(0).text=="Role22" and first.get_child(1).text=="18")
	assert(first.get_child(2).text=="School" and first.get_child(2).get_theme_color("font_color")==Color("8abdff"))
	pending.list.get_child(8).button_pressed = true
	assert(not first.button_pressed and pending.selected[2]==30)
	book.receive(144,"6:Leader:9".to_utf8_buffer(),9)
	ui.receive(book.snapshot(),factions)
	assert(pending.selected[2]==30)
	pending.reject.pressed.emit()
	assert(book.request(ui.events.pop_front(),9)==[145,"30"])
	book.receive(145,"9:30".to_utf8_buffer(),9)
	ui.receive(book.snapshot(),factions)
	assert(pending.visible and pending.selected[2]==22 and pending.list.get_child_count()==8)
	pending.accept.pressed.emit()
	assert(book.request(ui.events.pop_front(),9)==[143,"-1:22:Role22:0"])
	book.receive(143,codec.encode("friend_data",{1:8,2:22,3:"Role22",10:0}),9)
	ui.receive(book.snapshot(),factions)
	assert(pending.visible and pending.selected[2]==23 and ui.kind==1)
	for role in range(23,30):
		book.receive(145,("9:%d"%role).to_utf8_buffer(),9)
	ui.receive(book.snapshot(),factions)
	pending.accept.pressed.emit()
	assert(ui.events.is_empty() and pending.selected.is_empty())
	pending.close.pressed.emit()
	assert(not pending.visible and ui.panel.visible and ui.kind==1)
	ui.select(0)
	assert(ui.lines.get_child(0).get_child(0).role==22)
	print("PASS pending selection, 146 deduplication, 143/144/145 refresh and stale selection guard")

static func pages(ui):
	var rows := []
	for role in range(17):
		rows.append({1:role,2:role,3:"Guest",10:2})
	ui.receive({"open":false,"requests":[],"contacts":rows.slice(0,6)},{})
	ui.select(2)
	assert(ui.heading.text=="1/1" and ui.forward.disabled and ui.lines.get_child_count()==5)
	ui.refresh()
	assert(ui.heading.text=="1/2" and not ui.forward.disabled)
	ui.receive({"open":false,"requests":[],"contacts":rows},{})
	ui.turn(1)
	assert(ui.heading.text=="2/3" and ui.lines.get_child_count()==6)
	ui.select(3)
	ui.pending.close.pressed.emit()
	assert(ui.kind==2 and ui.page==2)
	ui.turn(-2)
	assert(ui.page==1 and ui.back.disabled)
	print("PASS contact tabs, six slots, page count and selection retained across invitations")

static func controls(ui,normal,active):
	ui.panel.hide()
	var images := {"Btn_Haohuu":normal,"Btn_Haohuu_Active":active,"Btn_Chan":normal,
		"Btn_Chan_Active":active,"Btn_Prev":normal,"Btn_Prev_Disable":active,
		"Btn_Next":normal,"Btn_Next_Disable":active}
	ui.receive({"open":true,"requests":[],"contacts":[]},{},{},images)
	var first = ui.tabs[0]
	var second = ui.tabs[1]
	assert(first.button_pressed and not first.disabled and not second.button_pressed)
	assert(first.button_group==second.button_group and not first.button_group.allow_unpress)
	assert(first.get_theme_stylebox("pressed").texture==active)
	assert(second.get_theme_stylebox("normal").texture==normal)
	assert(first.get_theme_color("font_pressed_color")==Color.TRANSPARENT)
	second.button_pressed = true
	assert(ui.kind==1 and not first.button_pressed and second.button_pressed)
	assert(first.get_theme_stylebox("normal").texture==normal)
	assert(second.get_theme_stylebox("hover_pressed").texture==active)
	assert(ui.back.disabled and ui.forward.disabled and ui.heading.text=="0/0")
	for command in [ui.back,ui.forward]:
		assert(command.size==Vector2(52,48))
		assert(command.get_theme_stylebox("disabled").texture==active)
		assert(command.get_theme_stylebox("normal").texture==normal)
	ui.forward.image_color = Color.RED
	assert(ui.forward.get_theme_stylebox("disabled").modulate_color==Color.RED)
	assert(ui.forward.get_theme_stylebox("normal").modulate_color==Color.RED)
	ui.forward.image_color = Color.WHITE
	ui.tabs[3].pressed.emit()
	assert(ui.pending.visible and not ui.tabs[3].toggle_mode and second.button_pressed)
	ui.pending.close.pressed.emit()
	first.colors(Color.WHITE,Color.YELLOW)
	first.show_background(false)
	assert(first.get_theme_stylebox("normal") is StyleBoxEmpty)
	assert(first.get_theme_color("font_color")==Color.WHITE)
	first.button_pressed = true
	assert(first.get_theme_color("font_pressed_color")==Color.YELLOW)
	first.colors()
	first.show_background(true)
	ui.panel.hide()
	ui.receive({"open":true,"requests":[],"contacts":[]},{})
	assert(ui.forward.size==Vector2(135,48))
	assert(not first.has_theme_stylebox_override("pressed"))
	assert(not first.has_theme_color_override("font_pressed_color") and first.text=="Hảo hữu")
	print("PASS grouped contacts, separate invitations, disabled paging, sprite states and label fallback")

static func reopen(ui):
	var response := {"open":true,"requests":[],"contacts":[{1:91,2:18,3:"Peer",10:1}]}
	ui.select(1)
	ui.receive(response,{})
	assert(ui.kind==1 and ui.panel.visible)
	ui.tabs[3].pressed.emit()
	assert(ui.pending.visible)
	for button in ui.panel.get_children():
		if button is Button and button.text=="Đóng":
			button.pressed.emit()
			break
	assert(not ui.panel.visible and not ui.pending.visible and not ui.popup.visible)
	ui.receive(response,{})
	assert(ui.kind==0 and ui.panel.visible and ui.tabs[0].button_pressed)
	print("PASS friend singleton, close nested requests and reopen on default tab")
