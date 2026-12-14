extends SceneTree
const Touch = preload("res://tests/touch.gd")
const Channel = preload("res://infra/network/channel.gd")
const Catalog = preload("res://infra/content/catalog.gd")

func _initialize():
	call_deferred("exercise")

func exercise():
	const Sprites = preload("res://game/actors/sprites.gd")
	var poses := [[[0,0,8,8,-1,-1]],null]
	for bad in [[],["a",0,0,0,0],["a",0,0,1,2],["a",0,0,-1,1],["a",0,0,1,1],["a",0,0,0,"1"]]:
		assert(Sprites.npc_pose(bad,poses,0.0).is_empty())
	assert(Sprites.npc_pose(["b",0,0,0,1],poses,1.0)==poses[0])
	assert(Sprites.valid_region(poses[0][0],Vector2(8,8)))
	assert(not Sprites.valid_region([1,0,8,8,0,0],Vector2(8,8)))
	assert(not Sprites.valid_region(null,Vector2(8,8)))
	print("PASS missing NPC frames, invalid count and region, adjacent valid animation")
	var inbox := Channel.new()
	var greeting := Channel.wrap({"op":"hello"})
	assert(inbox.consume(greeting.slice(0,3)).is_empty())
	var replies := inbox.consume(greeting.slice(3)+Channel.wrap({"op":"enter"}))
	assert(replies.size()==2 and replies[1].op=="enter")
	inbox.consume("ffffffff".hex_decode())
	assert(inbox.rejected)
	var link = preload("res://infra/network/loopback.gd").new()
	root.add_child(link)
	var connected:bool = await link.exchange()
	if not connected:
		push_error("Loopback exchange failed")
		quit(1)
		return
	assert(not Catalog.valid({"schema":2},1))
	var flow = preload("res://app/flow.gd").new()
	assert(flow.decide({"op":"select"})=="")
	assert(flow.decide({"op":"login"})=="login")
	flow.observe({"phase":"roster","role":1})
	assert(flow.decide({"op":"select"})=="select")
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	# HTTP and filesystem work finish on wall time, independent of render speed.
	var deadline := Time.get_ticks_msec()+45000
	while not scene.started and Time.get_ticks_msec()<deadline:
		await process_frame
	if not scene.started:
		push_error("No playable content within 45 seconds")
		quit(1)
		return
	var view := root.get_visible_rect().size
	var hub := Vector2(164,view.y-147)
	var strike := view-Vector2(160,147)
	var equip := Vector2(view.x-118,75)
	for gear in 2:
		root.push_input(Touch.contact(0,hub,true),true)
		for d in 8:
			root.push_input(Touch.drag(0,hub+Vector2.DOWN.rotated(d*PI/4)*79),true)
			await process_frame
			await process_frame
			var walk:Dictionary = scene.snapshot()
			assert(walk.facing==d and walk.action.ends_with("Run"))
			root.push_input(Touch.contact(1,strike,true),true)
			root.push_input(Touch.contact(1,strike,false),true)
			await process_frame
			var hit:Dictionary = scene.snapshot()
			assert(hit.striking and hit.owner==0)
			assert(hit.action==("MeleeWCut" if gear==0 else "FreeAttack"))
			while scene.snapshot().striking:
				await process_frame
		root.push_input(Touch.contact(0,hub,false),true)
		await process_frame
		assert(scene.snapshot().intent==Vector2.ZERO and scene.snapshot().action.ends_with("Stand"))
		root.push_input(Touch.contact(1,equip,true),true)
		root.push_input(Touch.contact(1,equip,false),true)
		await process_frame
		assert(scene.snapshot().armed==(gear==1))
	print("PASS framing, flow, live HTTP assets, eight headings, multitouch, release, two sets")
	quit()
