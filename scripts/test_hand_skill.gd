extends SceneTree

const Quick = preload("res://src/game/quickbar.gd")
const PanelScript = preload("res://src/ui/hotkeys.gd")

func _initialize():
	verify.call_deferred()

func words(line:Control) -> Array:
	return line.find_children("*","Label",true,false).map(func(label):return label.text)

func check_requirements():
	var skill := {"Type":1,"FactionID":0,"WeaponLimit":0}
	# The original lookup has no caption for category 21.
	for kind in [22,23,21,11]:
		skill.WeaponLimit = kind
		var expected := "Kỹ năng này yêu cầu vũ khí "+str({22:"Phi đao",23:"Tụ tiễn",21:"",11:"tay không hoặc Triền thủ"}[kind])+"!"
		assert(Quick.validate(skill,{"Category":12},0,0)==expected)
		assert(Quick.validate(skill,{},0,0)==("" if kind==11 else expected))
		assert(Quick.validate(skill,{"Category":kind},0,0)=="")
	print("PASS ranged and unarmed skill requirement notifications")

func verify():
	check_requirements()
	var skills := {}
	var learned := []
	var icons := {}
	for id in [1,7,10,11,12,13,14,15,16,17,18,19,20,21,22]:
		var key := str(id)
		icons[key] = [id*10,0,10,10]
		learned.append({2:id,3:0 if id==21 else 1,6:2})
		skills[key] = {"ID":id,"Icon":key,"Name":"Skill "+key,"Type":1,"IsArua":false,
			"TargetType":"self","FactionID":0,"SubID":0,"WeaponLimit":0}
	skills["1"].WeaponLimit = 11
	skills["7"].WeaponLimit = 12
	skills["10"].Type = 4
	skills["11"].Type = 5
	skills["12"].TargetType = "enemy"
	skills["13"].IsArua = true
	skills["14"].Type = 3
	skills["15"].FactionID = 2
	skills["16"].FactionID = 1
	skills["16"].SubID = 2
	skills["20"].IsArua = true
	var keys := "-1| 17 |bad|18|2147483648|0|21x|17|11|19"
	var bar := Quick.arrange(skills,keys,11)
	var data := Quick.editor(bar,"20_1",learned,skills,{},1,1,icons)
	# Ô chính chưa đặt thì hiện đòn đánh thường như vòng nút (KiemTheMobile#480).
	assert(data.slots[0].id==1 and data.slots[1].id==17 and data.slots[2]=={})
	assert(data.slots[3].id==18 and data.slots[4]=={} and data.slots[8].id==20)
	# Ba ô thêm: giá trị cũ không đọc được thì là ô trống, kỹ năng thì hiện như ô khác. Hai chỗ cuối không có ô nào hiện nên không giữ kỹ năng
	# khỏi danh sách chọn (KiemTheMobile#509).
	assert(data.slots.size()==9 and not data.slots[5] and not data.slots[6] and data.slots[7].id==17)
	assert(data.groups[0].map(func(s):return s.id)==[10,11,12])
	assert(data.groups[1].map(func(s):return s.id)==[10,11,12,19,22])
	assert(data.groups[2].map(func(s):return s.id)==[13])
	assert(data.slots[1].level==3 and data.groups[0][0].level==3 and data.groups[0][0].name=="Skill 10")
	assert(Quick.known(learned,10)==learned[2] and Quick.known(learned,999)=={} and Quick.known(null,10)=={})
	var blank := Quick.editor([],"20_1_extra",null,skills,{},1,1,icons)
	assert(blank.slots==[{},{},{},{},{},{},{},{},{}] and blank.groups==[[],[],[]])
	var ui := PanelScript.new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	var texture := ImageTexture.create_from_image(Image.create(256,16,false,Image.FORMAT_RGBA8))
	ui.textures = {"skill_icons":texture}
	var path := OS.get_environment("HAND_SHEET")
	if path:
		ui.textures.hand_skill = ImageTexture.create_from_image(Image.load_from_file(path))
	ui.open(data)
	assert(ui.visible and not ui.chooser.visible and not ui.icons[2].visible)
	assert(ui.icons[1].texture.region==Rect2(170,0,10,10))
	# Ô đang có kỹ năng hiện tên ngay cạnh ô (KiemTheMobile#404).
	assert(ui.names.map(func(label):return label.text)==["Skill 1","Skill 17","","Skill 18","","","","Skill 17","Skill 20"])
	for i in 9:
		for j in 9:
			assert(i==j or ui.buttons[i].get_rect().get_center().distance_to(ui.buttons[j].get_rect().get_center())>=(ui.buttons[i].size.x+ui.buttons[j].size.x)/2,"ô %d đè ô %d"%[i,j])
			assert(not ui.names[i].get_rect().intersects(ui.buttons[j].get_rect()),"tên ô %d đè ô %d"%[i,j])
		assert(not ui.names[i].get_rect().intersects(ui.reset_button.get_rect()))
	ui.buttons[0].pressed.emit()
	assert(ui.chooser.visible and ui.row.get_child_count()==4)
	ui.buttons[4].pressed.emit()
	assert(ui.selected==0)
	ui.cancel.pressed.emit()
	assert(ui.visible and not ui.chooser.visible and not ui.events)
	for index in 9:
		ui.buttons[index].pressed.emit()
		# Hộp chọn không che ô đang đặt.
		assert(not ui.popup.get_global_rect().intersects(ui.buttons[index].get_global_rect()))
		# Dòng đầu là kỹ năng đang nằm trong ô: xem được, không có nút Đặt.
		var held:Dictionary = data.slots[index]
		if held:
			var own:Button = ui.row.get_child(0)
			assert(words(own)==[held.name,"Cấp 3","Đang đặt"] and own.find_children("*","Button",true,false).is_empty())
			own.pressed.emit()
			assert(ui.events.pop_front()=={"op":"tree","action":"info","id":held.id,"slot":-1})
		var id := 13 if index==8 else 10
		var option:Button = ui.row.get_child(1 if held else 0)
		assert(option.get_child(0).texture.region.position.x==id*10)
		assert(words(option)==["Skill %d"%id,"Cấp 3"])
		# Chạm dòng chỉ xem chi tiết, hộp chọn vẫn mở; ấn Đặt mới gán.
		option.pressed.emit()
		assert(ui.chooser.visible and ui.events.pop_front()=={"op":"tree","action":"info","id":id,"slot":index})
		var assign:Button = option.find_children("*","Button",true,false)[0]
		assert(assign.text=="Đặt")
		assign.pressed.emit()
		assert(not ui.chooser.visible and ui.events.pop_front()=={"op":"hotkey","index":index,"id":id})
	var reset := Quick.assign(bar,"20_1",-1,-1)
	ui.reset_button.pressed.emit()
	assert(ui.events.pop_front()=={"op":"hotkey","index":-1,"id":-1})
	var cleared := Quick.saved_slots(reset["keys"])
	assert(cleared.size()==10 and cleared.all(func(id):return id==-1))
	# Sau Đặt lại chỉ còn đòn đánh thường đúng vũ khí ở ô chính, ô vòng sáng trống.
	var after := Quick.editor(Quick.arrange(skills,reset["keys"],12),reset.aura,learned,skills,{},1,1,icons)
	ui.refresh(after,-1)
	assert(ui.names.map(func(label):return label.text)==["Skill 7","","","","","","","",""])
	assert(ui.icons.map(func(icon):return icon.visible)==[true,false,false,false,false,false,false,false,false])
	ui.buttons[1].pressed.emit()
	await process_frame
	await process_frame
	for pane in [ui.frame,ui.popup]:
		for node in pane.get_children():
			if node is RichTextLabel:
				if pane==ui.frame:
					assert(node.get_theme_constant("outline_size")>=4)
					assert(node.get_theme_color("font_outline_color").get_luminance()<0.1)
				assert(node.size.y>=node.get_content_height())
				assert(node.position.y+node.size.y<=pane.size.y)
	assert(ui.row.size.y>ui.scroll.size.y and ui.row.size.x<=ui.scroll.size.x)
	# Đặt từ khung chi tiết: game báo ô vừa gán thì hộp chọn đóng.
	ui.refresh(after,1)
	assert(not ui.chooser.visible)
	ui.buttons[1].pressed.emit()
	assert(ui.popup.get_global_rect().end.x<=1280 and ui.popup.get_global_rect().end.y<=720)
	ui.cancel.pressed.emit()
	ui.close_button.pressed.emit()
	assert(not ui.visible and not ui.events)
	ui.open(blank)
	ui.buttons[5].pressed.emit()
	assert(ui.row.get_child_count()==0 and ui.chooser.visible)
	ui.cancel.pressed.emit()
	ui.free()
	print("PASS hand skill editor, nine slots, filters, picker, cancel, reset, scroll and reopen")
	quit()
