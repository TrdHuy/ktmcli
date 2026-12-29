extends RefCounted

class Capture extends Node:
	var preferences
	var character := {}
	var sent := []
	var reject := false
	var interrupted_count := 0

	func send_text(code:int,body:String) -> bool:
		sent.append([code,body])
		return not reject

	func interrupted():
		interrupted_count += 1

static func run(root,menu,model,Prefs,Session):
	var source:Dictionary = Prefs.defaults()
	source[1][11] = [9,12,-1,-1,-1]
	source[1][12] = 4
	source[3][4] = [8,-1,-1,-1,-1]
	var skills := {}
	for id in [8,9,10]:
		skills[str(id)] = {"ID":id,"IsArua":id==9,"Name":"K%d"%id,"Icon":"a",
			"Type":2,"WeaponLimit":0,"FactionID":0,"SubID":0}
	var items := {}
	for id in [1,2,3,4]:
		items[str(id)] = {"Name":"P%d"%id,"MedicineProp":[{"MagicName":"lifepotion_v"}]}
	items["2"].MedicineProp.append({"MagicName":"manapotion_v"})
	var bag := [{2:3,9:2},{2:1,9:1},{2:2,9:2},{2:1,9:1},{2:4,9:0}]
	var choices:Dictionary = model.choices([{2:10,3:1},{2:9,3:2}],skills,{}, {},0,0,items,bag,{},source)
	assert(choices.hp.map(func(x):return x.id)==[1,2,3] and choices.mp.size()==1)
	assert(choices.skills.size()==1 and choices.skills[0].id==10)
	assert(model.applied(source[1][11],skills)==[9,-1,-1,-1,-1])
	menu.events.clear()
	menu.textures.auto_arrow = ImageTexture.create_from_image(Image.create(41,20,false,Image.FORMAT_RGBA8))
	menu.open(source,choices)
	assert(menu.buttons[2].button_pressed)
	menu.buttons[1].button_pressed = true
	assert(menu.pages[1].visible and not menu.pages[2].visible)
	menu.buttons[2].button_pressed = true
	assert(menu.pages[2].visible and menu.buttons[2].position.x<menu.buttons[1].position.x)
	assert(menu.arrows.size()==8 and menu.arrows.all(func(arrow):return arrow.texture!=null))
	assert(menu.slots[0][4].text=="K9" and menu.slots[1][4].icon==null)
	assert(menu.slots[5][4].text=="P4" and menu.slots[7][4].text=="K8")
	menu.slots[7][4].pressed.emit()
	assert(menu.picker.visible and menu.grid.get_child_count()==2 and menu.grid.get_child(0).text=="Bỏ trống")
	menu.back.pressed.emit()
	assert(not menu.picker.visible and source[3][4][0]==8)
	for slot in [7,0,5]:
		if slot==0:
			menu.select(0)
		menu.slots[slot][4].pressed.emit()
		menu.grid.get_child(0 if slot==5 else 1).pressed.emit()
		assert(not menu.picker.visible)
	menu.fields[0][2].button_pressed = false
	menu.open(Prefs.defaults())
	assert(menu.draft[1][12]==1)
	menu.finish(false)
	# The two C# IList references survive Close. The other values stay local.
	assert(source[1][11][0]==10 and source[3][4][0]==10)
	assert(source[1][12]==4 and source[1][1] and not menu.events)
	menu.open(source,choices)
	# Bỏ một chiêu đã đặt ở cả hai trang; ô thuốc không có mục này (#402).
	menu.slots[5][4].pressed.emit()
	assert(menu.grid.get_child(0).text=="P1")
	menu.back.pressed.emit()
	for slot in [7,0]:
		assert(menu.slots[slot][4].text=="K10")
		menu.slots[slot][4].pressed.emit()
		menu.grid.get_child(0).pressed.emit()
		assert(not menu.picker.visible and menu.slots[slot][4].text=="Chiêu 1" and menu.slots[slot][4].icon==null)
	assert(source[3][4]==[-1,-1,-1,-1,-1] and source[1][11]==[-1,12,-1,-1,-1])
	for page in [0,2]:
		assert(menu.pages[page].get_children().any(func(node): return node is Label and node.text==menu.RING_HINT))
	source[4][1] = 8
	for entry in menu.fields:
		if not entry[2] is CheckButton:
			entry[2].value = -1
			assert(entry[2].value==entry[2].min_value)
			entry[2].value = 1500
			assert(entry[2].value==entry[2].max_value)
		else:
			entry[2].button_pressed = false
	menu.finish(true)
	var saved:Dictionary = menu.events.pop_front()
	assert(saved.values[4][1]==8 and saved.values[3][3]==2)
	assert(saved.values[1][2]==100 and saved.values[2][4]==12 and saved.values[2][9]==10)
	assert(saved.values[3][2]==1000 and not saved.values[1][1])
	var session = Session.new()
	session.driver.free()
	var link := Capture.new()
	link.preferences = Prefs.new()
	session.driver = link
	root.add_child(session)
	session.phase = "playing"
	session.perform("save_auto",saved)
	assert(link.sent.size()==2 and link.sent[0]==link.sent[1] and link.sent[0][0]==50015)
	var reader = Prefs.new()
	reader.load_role(link.sent[0][1])
	assert(reader.data==saved.values and link.character[52]==link.sent[0][1])
	session.perform("save_auto",{"values":source})
	assert(link.sent.size()==3)
	link.reject = true
	session.perform("save_auto",saved)
	assert(link.sent.size()==4 and link.interrupted_count==1 and session.phase=="disconnected")
	session.free()
	print("PASS auto tabs, skills, ordered medicines, cancelled edits, limits and save packet parity")
