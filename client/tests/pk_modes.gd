extends RefCounted

static func check(panel):
	panel.show()
	panel.panel.hide()
	panel.update_mode(0,0)
	assert(panel.mode.is_visible_in_tree() and not panel.modes.visible)
	panel.mode.pressed.emit()
	assert(panel.modes.visible and not panel.panel.visible)
	panel.mode.pressed.emit()
	assert(not panel.modes.visible and panel.events.is_empty())
	var choices := [0,1,2,4,6,3]
	var labels := ["Luyện công","Tổ đội","Bang hội","Thiện ác","Server","Đồ sát"]
	for i in choices.size():
		panel.mode.pressed.emit()
		var button:Button = panel.modes.options[i]
		assert(button.text==labels[i])
		button.pressed.emit()
		assert(not panel.modes.visible)
		assert(panel.events.pop_front()=={"op":"pk_mode","mode":choices[i]})
		# Selection does not change the displayed mode before the server reply.
		assert(panel.current_mode==0 and panel.mode.tooltip_text==labels[0])
		button.pressed.emit()
		assert(panel.events.is_empty())
	var textures := {}
	for key in ["PK_HoaBinh","PK_ToDoi","Pk_Bang","Pk_TatCa","Pk_ThienAc","Pk_Custom","Background_bg_thongtin","Icon_Infor","Line_Infor"]:
		textures[key] = ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	var keys := ["PK_HoaBinh","PK_ToDoi","Pk_Bang","Pk_TatCa","Pk_ThienAc","Pk_Custom","Pk_Custom"]
	for i in keys.size():
		panel.update_mode(i,45,textures,12.0)
		assert(panel.mode.icon==textures[keys[i]] and panel.mode.text.is_empty())
		assert(panel.mode.self_modulate.is_equal_approx(Color(1,0,0.8311391) if i==6 else Color.WHITE))
	assert(panel.modes.options[0].icon==textures.Icon_Infor and panel.modes.rules[4].texture==textures.Line_Infor)
	panel.mode.pressed.emit()
	panel.choose_mode(5)
	assert(panel.modes.visible and panel.events.is_empty())
	panel.mode.hide()
	assert(not panel.modes.visible)
	panel.mode.show()
	panel.panel.show()
	panel.update_mode(10,45,textures)
	assert(panel.mode.icon==textures.PK_HoaBinh and panel.pk_value.text.contains("45"))
	print("PASS PK trigger, six choices, custom mode, fallback and server confirmation")
