extends SceneTree

const Box = preload("res://src/ui/item_box.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var box := Box.new()
	root.add_child(box)
	var art := ImageTexture.create_from_image(Image.create(1200,480,false,Image.FORMAT_RGBA8))
	var fallback := AtlasTexture.new()
	fallback.atlas = art
	fallback.region = Rect2(0,0,80,80)
	var textures := {"items1":art,"bag_effects":art,"item_fallback":fallback}
	assert(Box.enlarge([3,0,0,36,34])==2 and Box.enlarge([1,0,0,72,72])==1 and Box.enlarge(null)==1)
	var potion := Box.reward(1,2,{"Name":"A","Series":2})
	potion.icon = [1,0,0,80,80]
	potion.unbound = true
	potion.usable = true
	box.type_text = "A"
	box.display({"id":1,"tier":0,"count":3},textures,false)
	assert(box.quantity_visible and box.quantity==3)
	box.display(potion,textures,false)
	assert(box.quantity_visible and box.quantity==2 and box.icon!=fallback)
	assert(box.underlay()==Color(1,1,1,0.12941177))
	box.quantity_visible = false
	assert(not box.quantity_visible)
	box.refresh_quantity(1)
	assert(not box.quantity_visible)
	box.quantity_visible = true
	assert(box.quantity_visible and box.quantity==1)
	box.refresh_quantity(2)
	potion.count = 1
	box.display(potion,textures,true)
	assert(box.use_time==0 and box.use_index==0 and not box.quantity_visible)
	box._process(0.51)
	assert(box.use_index==1)
	box.play_use()
	assert(box.use_index==0)
	for tick in 15:
		assert(box.use_index==tick)
		box._process(1.0/30)
	assert(not box.is_processing())
	box.play_use()
	var gear := Box.reward(2,3,{"Name":"B","IsEquip":true})
	gear.blocked = true
	gear.unbound = true
	gear.duration = "< 1h"
	gear.tier = 4
	box.display(gear,textures,true)
	assert(box.icon==fallback and not box.disabled and box.use_time<0)
	assert(box.quantity==1 and not box.quantity_visible and box.tier==4)
	assert(box.underlay()==Color(1,0,0,0.21176471))
	gear.blocked = false
	assert(box.underlay()==Color.TRANSPARENT)
	for pair in [[0,"ff2929"],[29,"ff2929"],[30,"ffbf29"],[69,"ffbf29"],[70,"57ff29"]]:
		assert(Box.durability_color(pair[0])==Color(pair[1]))
	for length in [10,9,9]:
		for step in length:
			assert(box.glow_index==step)
			box._process(1.0/length)
		assert(box.repeating and box.glow_index==0)
	box._process(0.12)
	box.display(gear,textures,true)
	assert(not box.repeating and box.glow_index==0)
	box.hide()
	assert(not box.is_processing())
	box.show()
	assert(box.is_processing())
	box.opened = false
	box.display({},textures,false)
	assert(not box.opened and box.type_text=="A" and box.disabled and not box.preview())
	assert(not box.icon and not box.quantity_visible and not box.tier and not box.is_processing())
	box.display({"locked":true},textures,false)
	assert(box.locked and not box.preview())
	box.opened = true
	box.display(potion,textures,false)
	assert(not box.locked and not box.disabled and not box.quantity_visible)
	var events := []
	box.pressed.connect(func(): events.append(box.preview()))
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = box.get_global_rect().get_center()
		mouse.pressed = down
		root.push_input(mouse,true)
	assert(events.size()==1 and events[0].row[2]==1)
	box.display(gear,textures,false)
	box.pressed.emit()
	assert(events.size()==2 and events[1].row[2]==2)
	box.free()
	rewards()
	print("PASS item box, click, reuse, overlay, frame sequences and reward inspection")
	quit()

func rewards():
	var panel := preload("res://src/ui/welfare.gd").new()
	root.add_child(panel)
	var items := {"37":{"Name":"A","Series":2},"38":{"Name":"B","IsEquip":true}}
	var row := {"goods":"37,3|38,1","threshold":1,"activity":1,"state":0,"id":1}
	var awards = panel.award_pages[634]
	awards.display({"kind":634,"rows":[row]},items,{},{})
	awards.cards[0].boxes.get_child(0).pressed.emit()
	var recharge = panel.bonus_pages[1]
	recharge.populate(1,[row],items,{},{})
	recharge.cards[0].strip.get_child(0).get_child(1).pressed.emit()
	var monthly = panel.monthly
	monthly.preview.display(monthly.entry({"goods":"37,4"},items,{}),{},false)
	assert(monthly.preview.mouse_filter!=Control.MOUSE_FILTER_IGNORE)
	monthly.preview.pressed.emit()
	var events := panel.drain_previews()
	assert(events.size()==3 and not panel.drain_previews())
	assert(events[0]=={"op":"inspect_item","row":{2:37,9:3,10:1,12:100,13:2}})
	assert(events[1].row[2]==38 and events[2].row[9]==4)
	assert(not panel.events)
	panel.free()
