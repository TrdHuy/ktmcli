extends RefCounted

static func request(cell:Dictionary,action:String) -> Dictionary:
	for choice in cell.actions:
		if choice.intent.action==action:
			return choice.intent
	return {}

static func run(root,model,view,driver):
	var bag = view.new()
	root.add_child(bag)
	bag.layout(Vector2(1280,720))
	var gear := {1:91,2:1,3:-1,4:0,7:0,9:1,10:0,11:0,12:29}
	var med := {1:92,2:2,3:-1,4:0,6:"2026-01-01 01:30:00",7:0,9:5,10:0,11:1}
	var role := {1:11,27:[gear,med]}
	var context := {"level":20,"route":2,"sex":1,"faction":3,"factions":{"3":{"Elemental":4}},"now":63902822400000}
	var items := {"1":{"IsEquip":true,"DetailType":7,"ListReqProp":[]},"2":{"IsEquip":false,"IsMedicine":true}}
	var data := {"capacity":18,"used":2,"slots":{
		0:{"id":1,"name":"Boot","source":gear,"count":1,"units":15,"color":Color.WHITE,"icon":[]},
		1:{"id":2,"name":"Drink","source":med,"count":5,"color":Color.WHITE,"icon":[1,0,0,20,20]}}}
	for pair in [[1,2],[5,20],[6,3],[7,4],[8,1]]:
		items["1"].ListReqProp.append({"ReqPropType":pair[0],"ReqPropValue":pair[1]})
		assert(model.eligible(items["1"],context))
		items["1"].ListReqProp[-1].ReqPropValue += 1
		assert(not model.eligible(items["1"],context))
		items["1"].ListReqProp[-1].ReqPropValue -= 1
	for pair in [[-1,""],[0,"< 1h"],[3600,"< 1h"],[3601,"1h"],[86399,"23h"],[86400,"1d"]]:
		assert(model.duration(pair[0])==pair[1])
	for pair in [[12,0],[13,1],[15,2],[17,3],[19,4],[24,4]]:
		data.slots[0].units = pair[0]
		assert(model.decorate(data,items,context).slots[0].tier==pair[1])
	var textures := {"items1":ImageTexture.create_from_image(Image.create(20,20,false,Image.FORMAT_RGBA8)),
		"bag_effects":ImageTexture.create_from_image(Image.create(1200,480,false,Image.FORMAT_RGBA8))}
	context.level = 19
	bag.display(model.decorate(data,items,context),textures)
	var first = bag.grid.get_child(0)
	var second = bag.grid.get_child(1)
	assert(first.entry.blocked and first.entry.strong==29 and first.is_processing())
	assert(second.icon and second.entry.unbound and second.entry.duration=="1h")
	assert(bag.grid.get_child(2).disabled)
	first.pressed.emit()
	var inspect:Dictionary = bag.events.pop_front()
	assert(inspect.op=="inspect_item" and inspect.actions.size()==3 and inspect.actions[0].label=="Trang bị")
	var equip:Dictionary = inspect.actions[0].intent
	bag.act(equip,false)
	assert(bag.prompt.visible and bag.events.is_empty())
	assert(bag.prompt.popup.dialog.title.text=="Thông báo" and bag.prompt.popup.dialog.cancel.visible)
	bag.prompt.popup.dialog.accept.pressed.emit()
	bag.act(bag.events.pop_front(),false)
	assert(bag.events.is_empty() and bag.selected.text.contains("khống chế"))
	bag.act(equip,true)
	assert(bag.prompt.visible and driver.request(equip,role,11)=="")
	bag.prompt.popup.dialog.accept.pressed.emit()
	bag.act(bag.events.pop_front(),true)
	var order:Dictionary = bag.events.pop_front()
	assert(order.op=="bag_modify" and driver.request(order,role,11)=="11:1:91:1:4:0:1:0:")
	assert(driver.request(order,role,12)=="")
	var consume := request(second.entry,"use")
	bag.act(consume,true)
	assert(bag.events.pop_front().ids==[92])
	var split := request(second.entry,"split")
	bag.act(split,true)
	assert(bag.prompt.popup.dialog.high==4)
	bag.prompt.popup.dialog.edit.text = "2"
	bag.prompt.popup.dialog.accept.pressed.emit()
	bag.act(bag.events.pop_front(),true)
	var output:Dictionary = bag.events.pop_front()
	assert(driver.request(output,role,11)=="11:6:92:2:-1:0:3:1:2")
	output.amount = 5
	assert(driver.request(output,role,11)=="")
	bag.act(request(second.entry,"share"),true,"B")
	bag.advertisement.channel.select(4)
	bag.advertisement.content.text = "<b>Text</b>"
	bag.advertisement.preview.pressed.emit()
	assert(bag.advertisement.inspection=={"op":"inspect_item","row":second.entry.source})
	bag.advertisement.ok.pressed.emit()
	bag.act(bag.events.pop_front(),true)
	var share:Dictionary = bag.events.pop_front()
	assert(share.op=="warehouse" and share.channel==7 and share.content=="Text" and share.to=="B")
	var discard := request(second.entry,"discard")
	bag.act(discard,true)
	var dialog = bag.prompt.popup.dialog
	assert(dialog.title.text=="Vứt bỏ" and dialog.cancel.visible)
	assert(dialog.rich.get_parsed_text()=="Xác nhận vứt bỏ vật phẩm %s?"%second.entry.name)
	dialog.cancel.pressed.emit()
	dialog.accept.pressed.emit()
	assert(bag.events.is_empty() and driver.request(discard,role,11)=="")
	bag.act(discard,true)
	bag.prompt.popup.dialog.accept.pressed.emit()
	bag.act(bag.events.pop_front(),true)
	var drop:Dictionary = bag.events.pop_front()
	assert(driver.request(drop,role,11)=="11:0:92:2:-1:0:5:1:")
	for field in [1,2,3,7,9,10,11]:
		med[field] += 1
		assert(not driver.current(drop.item,role) and driver.request(drop,role,11)=="")
		med[field] -= 1
	med[9] = 4
	med[10] = 1
	data = data.duplicate(true)
	data.slots[1].count = 4
	bag.display(model.decorate(data,items,context),textures)
	assert(bag.grid.get_child(1)==second and second.use_time==0 and not second.entry.unbound)
	assert(not request(second.entry,"discard"))
	second._process(0.51)
	assert(second.use_index==1 and second.is_processing())
	for tick in 14:
		second._process(1.0/30)
	assert(second.use_time<0 and not second.is_processing())
	bag.act(discard,true)
	assert(not bag.prompt.visible and not bag.events)
	assert(bag.deposits.keys()==[1,2])
	for button in bag.deposits.values():
		button.pressed.emit()
	assert(bag.events.is_empty())
	var original:String = bag.title.text
	data.used = 3
	data.capacity = 24
	data.slots[1].count = 2
	med[9] = 2
	bag.before_update([{"reload":true}])
	bag.display(model.decorate(data,items,context),textures)
	assert(second.use_time<0 and bag.grid.get_child_count()==24 and bag.title.text==original)
	bag.count_refresh.timeout.emit()
	assert(bag.title.text.ends_with("3/24"))
	data.slots[1].count = 1
	med[9] = 1
	bag.before_update([{"row":med}])
	bag.display(model.decorate(data,items,context),textures)
	assert(second.use_time==0)
	data.slots.erase(1)
	data.capacity = 6
	bag.display(data,textures)
	assert(second.entry.is_empty() and second.disabled and bag.grid.get_child_count()==6)
	bag.hide()
	assert(not first.is_processing() and first.entry.is_empty() and bag.count_refresh.is_stopped())
	bag.free()
	print("PASS bag cells, requirements, timer, tier, consumption, tooltip actions, stale rows and 131")
