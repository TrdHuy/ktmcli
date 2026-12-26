extends RefCounted

static func run(root,menu,display,flow):
	load_numbers(display)
	root.add_child(menu)
	menu.show()
	menu.layout(Vector2(2230,1080))
	assert(menu.panel.position==Vector2(321,40.5))
	var original:Array = display.load_values("",true)
	menu.open(original)
	assert(menu.controls.size()==15 and menu.OPTIONS.size()==11)
	assert(menu.readouts[0].text=="100%" and menu.readouts[1].text=="100%")
	assert(menu.readouts[2].text=="300" and menu.readouts[14].text=="Trung bình")
	for quality in 4:
		menu.controls[14].value = quality
		assert(menu.readouts[14].text==["Vô hiệu hóa","Trung bình","Vừa","Cao"][quality])
	menu.controls[0].value = -1
	menu.controls[1].value = 1.2
	menu.controls[2].value = 475
	assert(menu.readouts[0].text=="0%" and menu.readouts[1].text=="100%" and menu.readouts[2].text=="450")
	menu.controls[2].value = 1
	assert(menu.readouts[2].text=="150")
	menu.controls[3].button_pressed = true
	menu.close.pressed.emit()
	assert(not menu.events and not menu.panel.visible)
	menu.open(original)
	assert(menu.controls[2].value==300 and not menu.controls[3].button_pressed)
	# Bốn hàng mỗi cột: "Buff" cuối cột hai, "đạn" đầu cột ba.
	assert(menu.controls[11].position==Vector2(menu.controls[7].position.x,285))
	assert(menu.controls[10].position.y==0 and menu.controls[10].position.x>menu.controls[7].position.x)
	for selected in menu.OPTIONS:
		menu.controls[selected].button_pressed = true
		menu.controls[0].value = 0.629
		menu.controls[1].value = 0.125
		menu.controls[2].value = 370
		menu.controls[14].value = 2
		menu.save.pressed.emit()
		menu.save.pressed.emit()
		var intent:Dictionary = menu.events.pop_front()
		assert(intent.op=="save_settings" and not menu.events)
		var decoded:Array = display.load_values(display.encode(intent.values),true)
		assert(decoded==intent.values and decoded.slice(0,3)==[62,12,370] and decoded[14]==2)
		menu.open(decoded)
		for field in menu.OPTIONS:
			assert(menu.controls[field].button_pressed==(field==selected))
		menu.controls[selected].button_pressed = false
	assert(original==display.load_values("",true))
	menu.quit_game.pressed.emit()
	var quit:Dictionary = menu.events.pop_front()
	assert(quit=={"op":"confirm_quit"} and menu.panel.visible)
	assert(flow.decide(quit)=="" and flow.decide({"op":"settings_quit"})=="")
	flow.phase = "playing"
	assert(flow.decide(quit)=="confirm_quit" and flow.decide({"op":"settings_quit"})=="settings_quit")
	menu.free()
	print("PASS settings ranges, quality, cancel, save once, all 11 flags, reopen and guarded quit request")

static func load_numbers(display):
	var input := "-2147483648|+2147483647|300|1|+1|0000000000000000000001|\t1\r|\u001f1|-1|2|0|1.0|1e0|01|1"
	assert(display.load_values(input,true)==[-2147483648,2147483647,300,1,1,1,1,0,0,0,0,0,0,1,1])
	var overflow := "2147483648|-2147483649|18446744073709551617|1|0|0|1|0|1|0|0|0|1|0|99999999999999999999999"
	for mobile in [true,false]:
		assert(display.load_values(overflow,mobile)==[100,100,300,1,0,0,1,0,1,0,0,0,1,0,1 if mobile else 3])
