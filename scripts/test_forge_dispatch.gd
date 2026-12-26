extends SceneTree

func _initialize():
	start.call_deferred()

func start():
	check()
	quit()

func check():
	var flow = preload("res://src/flow/session_rules.gd").new()
	var card = preload("res://src/ui/item_details.gd").new()
	root.add_child(card)
	for op in ["signet_item","enhance_item","level_up_item"]:
		for action in ["add","remove"]:
			var intent := {"op":op,"action":action,"owner":7,"id":12,"index":-2 if action=="add" else 0}
			card.choose(intent)
			var event:Dictionary = card.events.pop_front()
			assert(event==intent)
			flow.observe({"phase":"playing","role":7})
			assert(flow.decide(event)==op,"Dropped "+op+" "+action)
			for phase in ["guest","creation","disconnected"]:
				flow.observe({"phase":phase})
				assert(flow.decide(event)=="")
	card.free()
	print("PASS forge tooltip dispatch")
