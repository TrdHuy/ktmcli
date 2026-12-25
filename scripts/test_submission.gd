extends SceneTree

const Form = preload("res://src/ui/submission.gd")
const Card = preload("res://src/ui/item_details.gd")
const Rating = preload("res://src/game/item_details.gd")
const Model = preload("res://src/game/submission.gd")
const Packet = preload("res://src/infra/network/driver/submission.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")

func _initialize():
	verify.call_deferred()

func tap(x:int,y:int):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x,y)/1.5
		event.pressed = down
		root.push_input(event,true)

func verify():
	var records := {"106":{"Name":"Leaf","IsEquip":false,"Level":1,"BindType":0,"Price":15,
		"DetailType":0,"Icon":"item","IconBundleDir":"pack","Intro":"Leaf test"},
		"107":{"Name":"Gear","IsEquip":true}}
	var goods := []
	for i in 16:
		goods.append({1:37+i,2:106,3:-1,4:0,7:0,9:1,10:0,11:5+i})
	goods.append({1:64,2:107,3:-1,4:0,7:0,9:1,10:0,11:0})
	goods.append({1:65,2:107,3:-1,4:0,7:0,9:1,10:0,11:1})
	var icons := {"pack/item":[1,0,0,8,8]}
	var ui := Form.new()
	root.add_child(ui)
	var info := Card.new()
	root.add_child(info)
	ui.layout(Vector2(1280,720))
	info.layout(Vector2(1280,720))
	var path := OS.get_environment("SUBMIT_SHEET")
	if path:
		ui.textures.submission = ImageTexture.create_from_image(Image.load_from_file(path))
	ui.textures.items1 = ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	ui.wallet(["A","B","C","D"])
	var model := Model.new()
	var request := Packet.open(50078,Proto.encode("g2_c_input_items",{1:"Items",2:"<color=green>Choose</color>",3:"Count",4:"marker"}))
	model.open(request,goods,records)
	ui.display(model.view(icons,36),true)
	assert(ui.description.get_parsed_text()=="Choose" and ui.detail.text=="Count")
	assert(not ui.equipment.visible and ui.placed.get_child_count()==15)
	assert(ui.cells.get_child_count()==36 and ui.cells.get_child(5).icon)
	assert(ui.funds[3].text=="D")
	await process_frame
	await process_frame
	tap(1177,357)
	assert(ui.events.size()==1)
	var inspect:Dictionary = ui.events.pop_front()
	assert(inspect.row[1]==37 and inspect.actions[0].label=="Đặt lên")
	var card:Dictionary = Rating.new().details(inspect.row,{},records,{},{},{},inspect.actions)
	info.display(card,icons,ui.textures)
	await process_frame
	await process_frame
	var target:Vector2 = info.actions.get_child(0).get_global_rect().get_center()*1.5
	tap(roundi(target.x),roundi(target.y))
	assert(not info.visible and info.events.size()==1)
	var action:Dictionary = info.events.pop_front()
	assert(action.action=="put" and ui.accepts(action))
	assert(model.put(action.id)=="")
	ui.display(model.view(icons,36))
	assert(not ui.accepts(action) and ui.cells.get_child(5).disabled)
	assert(ui.placed.get_child(0).entry.source[1]==37 and ui.detail.text=="Count")
	tap(1458,910)
	assert(ui.events.size()==1 and ui.events.pop_front().action=="send")
	var reply = Proto.decode("c2_g_input_items",Packet.encode(model.submit()))
	assert(reply[1][0][1]==37 and reply[2]=="marker")
	ui.placed.get_child(0).pressed.emit()
	var remove:Dictionary = ui.events.pop_front().actions[0]
	assert(remove.label=="Tháo xuống" and remove.intent.id==0)
	model.remove(remove.intent.id)
	assert(model.view(icons,36).bag[5].source[1]==37)
	for id in range(37,52):
		assert(model.put(id)=="")
	assert(model.put(52).contains("tối đa"))
	model.remove(2)
	model.put(52)
	reply = Proto.decode("c2_g_input_items",Packet.encode(model.submit()))
	assert(reply[1].size()==15 and reply[1][2][1]==52 and reply[1][3][1]==40)
	for required in [true,false]:
		var gear := Packet.open(50079,Proto.encode("g2_c_input_equip_and_materials",{1:"Gear",4:required,5:"G"}))
		model.open(gear,goods,records)
		assert(model.submit().warning.contains("trang bị"))
		model.put(64)
		assert(model.put(65).contains("gỡ") and model.submit().has("warning")==required)
		model.put(37)
		model.put(38)
		ui.display(model.view(icons,36),true)
		assert(ui.equipment.visible and ui.equipment.entry.source[1]==64)
		assert(ui.placed.get_child(0).entry.source[1]==38 and ui.placed.get_child(1).disabled)
		assert(not ui.cells.get_child(5).entry)
		reply = Proto.decode("c2_g_input_equip_and_materials",Packet.encode(model.submit()))
		assert(reply[1][1]==64 and reply[2].size()==1 and reply[2][0][1]==38 and reply[3]=="G")
		ui.equipment.pressed.emit()
		var selected:Dictionary = ui.events.pop_front().actions[0].intent
		assert(selected.id==-1)
		model.remove(selected.id)
		assert(model.view().bag.values().any(func(cell): return cell.source[1]==64))
		model.sync([goods[0]])
		assert(not model.view().placed)
	ui.display({})
	assert(ui.code.visible and not ui.bag.visible and not ui.equipment.visible)
	ui.code.text = "fake"
	ui.send.pressed.emit()
	assert(ui.events.pop_front().value=="fake")
	ui.close.pressed.emit()
	assert(not ui.visible and not ui.accepts(action) and not ui.events)
	info.free()
	ui.free()
	print("PASS submission grids, card actions, taps, item/gear packets, capacity, stale picks and gift code")
	quit()
