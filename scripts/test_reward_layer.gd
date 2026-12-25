extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var view := preload("res://src/ui/view.gd").new()
	root.add_child(view)
	var rewards = view.rewards
	assert(rewards in view.layers.on_top.get_children())
	assert(rewards.get_index()>view.item_details.get_index())
	view.startup.hide()
	var area := root.get_visible_rect().size
	view.layout(area)
	# A top-level child of a bag could obscure its own item detail panel.
	for ad in [view.warehouse.advertisement,view.bag.advertisement,view.profile.gear.prompt]:
		assert(not ad.top_level and ad in view.layers.on_top.get_children())
		assert(ad.get_index()<view.item_details.get_index())
		var source := {1:33,2:7,9:1}
		ad.present({"action":"share"},{"source":source,"id":7,"name":"Đá","count":1},{},"")
		ad.preview.pressed.emit()
		assert(view.drain()==[{"op":"inspect_item","row":source}])
		assert(view.drain().is_empty() and ad.visible)
		ad.dismiss()
	var probe := Button.new()
	probe.toggle_mode = true
	probe.position = area/2-Vector2(120,60)
	probe.size = Vector2(240,120)
	view.layers.add_ui(probe)
	var item := {"id":7,"name":"Đá","count":2,"color":Color.GOLD,"icon":[]}
	rewards.push(item)
	rewards.push(item)
	rewards._process(0.5)
	var flying = rewards.get_child(0)
	assert(flying.get_child(3).text=="SL: 4")
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = area/2
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event,true)
	assert(probe.button_pressed)
	rewards.push(item)
	assert(rewards.pending[7].count==2)
	view.show_session({"phase":"loading_region","role":9,"enabled":false})
	assert(not rewards.queue and not rewards.pending)
	assert(not flying.is_queued_for_deletion())
	rewards._process(0.5)
	assert(rewards.get_child_count()==1)
	view.show_session({"phase":"guest","role":9,"enabled":false})
	assert(flying.is_queued_for_deletion())
	view.free()
	print("PASS reward layer above details, click through and discard only queued items while loading")
	quit()
