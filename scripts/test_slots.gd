extends SceneTree

const View = preload("res://src/ui/view.gd")
const Flow = preload("res://src/flow/session_rules.gd")
const Reel = preload("res://src/ui/daily_slot.gd")
const ListPanel = preload("res://src/ui/slot_list.gd")

func _initialize():
	verify.call_deferred()

func tap(node:Control):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = node.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)

func finish(cell:Reel):
	for i in 1200:
		if cell.reel.passed>=cell.reel.stop:
			break
		cell._process(1.0/60)
	assert(cell.reel.passed==cell.reel.stop and cell.reel.offset==0)

func check_spin(cell:Reel):
	cell.play_entry(cell.prizes[2].duplicate())
	assert(cell.reel.stop==-1)
	cell.play_entry(cell.prizes[2])
	assert(cell.reel.stop==32)
	finish(cell)
	assert(cell.reel.first==2 and cell.tiles[2].position.y==0)
	cell.play("37,1")
	assert(cell.reel.stop==34)
	finish(cell)
	assert(cell.reel.first==0)
	cell.play_entry(cell.prizes[4])
	finish(cell)
	assert(cell.reel.first==4)
	cell.play_entry(cell.prizes[1],true)
	assert(cell.reel.stop==31 and cell.reel.first==0)
	cell._process(0.1)
	var before:float = cell.reel.offset
	cell.halt()
	cell._process(0.1)
	assert(before>0 and cell.reel.offset==before and cell.reel.stop==-1)
	cell.play("37,2")
	assert(cell.reel.stop==31)
	cell.play("37,99")
	assert(cell.reel.stop==31)

func simulation():
	var reel = preload("res://src/ui/slot_simulation.gd").new()
	var values := [{"id":1},{"id":1},{"id":2}]
	reel.replace(values)
	assert(reel.find_node(values[1])==1 and reel.find_node({"id":1})==-1)
	reel.stop_index = 1
	reel.auto_play = true
	reel.activate()
	assert(reel.stop==7 and reel.speed==100)
	reel.advance(1.1)
	assert(reel.passed==0)
	reel.advance(0.01)
	assert(reel.first==1 and reel.passed==1)
	reel.halt()
	reel.advance(1)
	assert(reel.passed==1)
	reel.rearrange()
	assert(reel.first==0)
	reel.replace([])
	reel.activate()
	assert(reel.stop==-1)

func verify():
	simulation()
	var screen := View.new()
	root.add_child(screen)
	screen.startup.hide()
	screen.show_session({"phase":"playing","enabled":true,"name":"Test","role":9})
	screen.layout(Vector2(1280,720))
	var flow := Flow.new()
	flow.phase = "playing"
	var panel = screen.welfare
	var art := {"items1":ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))}
	var path := OS.get_environment("SLOT_ART")
	if path:
		art.hand_skill = ImageTexture.create_from_image(Image.load_from_file(path+"/hand_skill.png"))
	var items := {"37":{"Name":"Gift","Series":3,"IconBundleDir":"d","Icon":"i"},"40":{"Name":"Gear","IsEquip":true}}
	var icons := {"d/i":[1,0,0,16,16]}
	panel.open_window(false,art)
	for kind in [541,543]:
		panel.choose(kind)
		screen.drain()
		var data := {"kind":kind,"rows":[{"id":1,"state":1,"threshold":1,"goods":"37,1|37,2|37,1|bad|404,2|37,4|37,5|40,1"}],
			"step":0,"record":2,"open":true,"received_ms":Time.get_ticks_msec()}
		panel.receive(data,items,icons,art)
		var cell:Reel = panel.slots.cells[0]
		var popup:ListPanel = panel.slots.popup
		await process_frame
		await process_frame
		tap(cell.preview)
		await process_frame
		await process_frame
		assert(popup.visible and popup.rewards.get_child_count()==6)
		assert(popup.heading.get_parsed_text().contains("ngẫu nhiên một món"))
		assert(popup.heading.get_content_height()<=popup.heading.size.y)
		assert(popup.rewards.size.x>popup.scroll.size.x and popup.scroll.scroll_horizontal==0)
		if path:
			assert(popup.back.icon.region==Rect2(648,953,42,50))
			assert(popup.frame.get_theme_stylebox("panel").region_rect==Rect2(823,953,450,380))
		var preview = popup.rewards.get_child(1)
		assert(preview.icon and preview.entry.count==2)
		tap(preview)
		var batch:Array = screen.drain()
		assert(batch.size()==1 and flow.decide(batch[0])=="inspect_item")
		assert(batch[0].row=={2:37,9:2,10:1,12:100,13:3})
		tap(panel.claim)
		assert(screen.drain().is_empty() and popup.visible)
		popup.scroll.scroll_horizontal = 500
		await process_frame
		var gear = popup.rewards.get_child(5)
		assert(gear.entry.strong==100)
		tap(gear)
		assert(screen.drain().pop_front().row[2]==40)
		tap(popup.back)
		assert(not popup.visible and popup.rewards.get_child_count()==0)
		tap(cell.preview)
		assert(popup.visible and popup.scroll.scroll_horizontal==0)
		popup.dismiss()
		popup.display(cell.prizes,{},ListPanel.RANDOM,true)
		popup.rewards.get_child(0).pressed.emit()
		assert(popup.events.pop_front()=={"op":"reward_selected","row":cell.prizes[0].source})
		var old = popup.rewards.get_child(0)
		var intent := {"op":"closed","index":1}
		popup.display(cell.prizes,{},ListPanel.RANDOM,true,intent)
		intent.index = 2
		old.pressed.emit()
		assert(popup.events.is_empty())
		popup.rewards.get_child(0).pressed.emit()
		popup.back.pressed.emit()
		popup.back.pressed.emit()
		assert(popup.events.pop_front()=={"op":"reward_selected","row":cell.prizes[0].source})
		assert(popup.events.pop_front()=={"op":"closed","index":1} and not popup.events)
		popup.display(cell.prizes,{},ListPanel.RANDOM,false,intent)
		popup.dismiss()
		assert(not popup.events and not popup.close_action)
		check_spin(cell)
		tap(cell.preview)
		assert(popup.visible)
		panel.choose(637)
		assert(not popup.visible and cell.reel.stop==-1)
	panel.dismiss()
	screen.free()
	print("PASS slots and reward list, both tabs, rolling order, stop, previews, scrolling and modal input")
	quit()
