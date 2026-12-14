extends SceneTree
const Channel = preload("res://channel.gd")

func _initialize() -> void:
	call_deferred("exercise")

func finger(slot: int, point: Vector2, down: bool) -> void:
	var contact := InputEventScreenTouch.new()
	contact.index = slot
	contact.pressed = down
	contact.position = point
	root.push_input(contact,true)

func exercise() -> void:
	var inbox := Channel.new()
	var greeting := Channel.wrap({"op":"hello"})
	assert(inbox.consume(greeting.slice(0,3)).is_empty())
	var replies := inbox.consume(greeting.slice(3)+Channel.wrap({"op":"enter"}))
	assert(replies.size()==2 and replies[1].op=="enter")
	inbox.consume("ffffffff".hex_decode())
	assert(inbox.rejected)
	var field = load("res://field.tscn").instantiate()
	root.add_child(field)
	await process_frame
	var bounds := root.get_visible_rect().size
	var hub := Vector2(164,bounds.y-147)
	finger(2,hub,true)
	for heading in 8:
		var movement := InputEventScreenDrag.new()
		movement.index = 2
		movement.position = hub+Vector2.DOWN.rotated(heading*PI/4)*78
		root.push_input(movement,true)
		await process_frame
		await process_frame
		assert(field.pad.octant==heading and field.mode=="stride")
	var trigger := bounds-Vector2(160,147)
	finger(5,trigger,true)
	assert(field.mode=="pulse" and field.pad.intent.length()>0.5)
	finger(5,trigger,false)
	assert(field.pad.owner_finger==2)
	finger(2,hub,false)
	assert(field.pad.intent.is_zero_approx())
	finger(3,Vector2(bounds.x-118,75),true)
	assert(field.population==50)
	print("PASS framing, eight headings, multitouch, density")
	quit()
