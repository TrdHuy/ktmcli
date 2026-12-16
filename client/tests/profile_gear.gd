extends RefCounted

static func run(root,profile,model,modify,storage):
	var ui = profile.new()
	root.add_child(ui)
	ui.show()
	ui.panel.show()
	var grid = ui.gear
	var goods := [{1:1000,2:10,3:-1},{1:1001,2:10,3:17}]
	for offset in [0,100]:
		for pos in 17:
			goods.append({1:300+offset+pos,2:10+offset+pos,3:offset+pos,4:2,7:0,9:1,10:1,11:-1,12:75,13:4})
	var role := {1:9,27:goods}
	var session := {"goods":goods,"local_id":9,"name":"A","vitals":{"level":37},"faction":2,
		"honor":10,"prestige":21,"wealth":1234567}
	var tables := {"factions":{"2":{"Name":"School","Elemental":4}},
		"parts":{"FemaleArmor":{"3":"Armor"},"FemaleWeapon":{"4":"Weapon","7":"Spare"},
			"FemaleHead":{"2":"Hat"},"FemaleMantle":{"5":"Cape"},"Rider":{"6":"Horse"}}}
	var items := {"10":{"ResFemale":2},"11":{"ResFemale":3},"25":{"ResFemale":5},
		"13":{"ResFemale":4,"IsEquip":true,"DetailType":1},"113":{"ResFemale":7,"IsEquip":true,"DetailType":1}}
	var first := {}
	var sheet := ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	for spare in [false,true]:
		grid.reserve.button_pressed = spare
		var state = model.snapshot(session,spare)
		var card = model.build(state,tables,{4:{"name":"Fire"}},items,1)
		assert(card.gear.size()==17 and state.wealth==123 and state.world==10 and state.prestige==21)
		assert(card.skin.Weapon==("Spare" if spare else "Weapon") and card.skin.Rider=="")
		if not spare:
			assert(card.skin.Armor=="Armor" and card.skin.Head=="Hat" and card.skin.Mantle=="Cape")
		var source:Dictionary = card.gear[3]
		assert(source[3]==(103 if spare else 3))
		card.slots[3] = {"source":source,"name":"Item","color":Color.WHITE,"count":1,"id":source[2],"icon":[]}
		model.prepare(card,items,{})
		grid.display_own(card,{},state)
		assert(grid.waiting_for_pose and grid.model_id==9 and grid.skin.Weapon==card.skin.Weapon)
		if spare:
			assert(grid.frames[0][0][2][0]==0)
		else:
			assert(not grid.frames)
		grid.animate([[[0,sheet,[int(spare),0,1,1,0,0],5]]])
		assert(not grid.waiting_for_pose and grid.frames[0][0][2][0]==int(spare))
		assert(grid.identity.text.contains("37") and grid.faction.text.contains("Fire"))
		assert(grid.equipment.size()==17 and grid.equipment[0].disabled and not grid.equipment[3].disabled)
		grid.show_item(0)
		assert(grid.events.is_empty())
		grid.equipment[3].pressed.emit()
		var popup = grid.events.pop_front()
		assert(popup.op=="inspect_item" and popup.row==source)
		assert(popup.actions[0].label=="Tháo xuống" and popup.actions[1].label=="Quảng bá")
		grid.act(popup.actions[0].intent)
		var order = grid.events.pop_front()
		assert(order.op=="bag_modify")
		assert(modify.request(order,role,9)==("9:2:403:113:1103:0:1:-1:" if spare else "9:2:303:13:-1:0:1:-1:"))
		if not spare:
			first = order
		else:
			grid.act(first)
			assert(grid.events.is_empty())
		grid.act(popup.actions[1].intent,"Recipient")
		grid.prompt.ok.pressed.emit()
		assert(grid.prompt.visible and grid.events.is_empty())
		grid.prompt.content.text = "<b>Item</b>"
		grid.prompt.preview.pressed.emit()
		assert(grid.prompt.inspection=={"op":"inspect_item","row":source})
		grid.prompt.ok.pressed.emit()
		var post = grid.events.pop_front()
		assert(post.op=="warehouse" and post.content=="Item")
		var warehouse = storage.new()
		assert(warehouse.request(post,role,9,"A",[])[0]==159)
		var before:int = source[3]
		source[3] = -1
		assert(grid.state!=model.snapshot(session,spare))
		assert(modify.request(order,role,9)=="" and warehouse.request(post,role,9,"A",[]).is_empty())
		source[3] = before
		assert(modify.request(order,role,8)=="" and warehouse.request(post,role,8,"A",[]).is_empty())
	ui.panel.hide()
	assert(not grid.visible and not grid.frames and grid.state.is_empty() and grid.reserve.button_pressed)
	ui.free()
	print("PASS own profile 17 slots, reserve preview, removal 131, advertise 159, stale position and role")
