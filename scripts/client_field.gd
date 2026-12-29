extends SceneTree

# Cảnh sau khi vào màn đăng nhập, dùng gói nội dung tải qua HTTP: tám hướng, hai ngón, đổi vũ khí, hai bộ nhân vật.
# Cần scripts/serve.py đang chạy; scripts/verify.sh gọi file này.
const Touch = preload("res://tests/touch.gd")

func _initialize():
	exercise.call_deferred()

func exercise():
	root.add_child(load("res://app/main.tscn").instantiate())
	await process_frame
	var client = root.get_child(-1).get_child(0)
	var ui = client.ui.state.view
	# HTTP and filesystem work finish on wall time, independent of render speed.
	var deadline := Time.get_ticks_msec()+45000
	while not client.opened and Time.get_ticks_msec()<deadline:
		# Máy chưa có gói nội dung thì client hỏi trước khi tải.
		if client.frame.update.phase=="confirm" and ui.client_dialog.visible:
			ui.client_dialog.reply(true)
		await process_frame
	if not client.opened:
		push_error("No playable content within 45 seconds")
		quit(1)
		return
	var view := root.get_visible_rect().size
	var hub := Vector2(164,view.y-147)
	var strike:Vector2 = view-client.game.field.pad.ATTACK*client.game.field.pad.canvas_scale(view)
	var equip := Vector2(view.x-118,75)
	# Login shows neither the world nor its controls, and they ignore touches.
	while not ui.form.visible:
		await process_frame
	await process_frame
	assert(not client.game.field.is_visible_in_tree() and not ui.hud.visible and not ui.radar.visible)
	root.push_input(Touch.contact(0,hub,true),true)
	root.push_input(Touch.drag(0,hub+Vector2(79,0)),true)
	await process_frame
	assert(client.snapshot().intent==Vector2.ZERO)
	root.push_input(Touch.contact(0,hub,false),true)
	# The remaining cases exercise the mounted field without a session.
	ui.in_scene = true
	for gear in 2:
		root.push_input(Touch.contact(0,hub,true),true)
		for d in 8:
			root.push_input(Touch.drag(0,hub+Vector2.DOWN.rotated(d*PI/4)*79),true)
			await process_frame
			await process_frame
			var walk = client.snapshot()
			assert(walk.facing==d and walk.action.ends_with("Run"))
			root.push_input(Touch.contact(1,strike,true),true)
			root.push_input(Touch.contact(1,strike,false),true)
			await process_frame
			var hit = client.snapshot()
			assert(hit.striking and hit.owner==0)
			assert(hit.action==("MeleeWCut" if gear==0 else "FreeAttack"))
			while client.snapshot().striking:
				await process_frame
		root.push_input(Touch.contact(0,hub,false),true)
		await process_frame
		assert(client.snapshot().intent==Vector2.ZERO and client.snapshot().action.ends_with("Stand"))
		root.push_input(Touch.contact(1,equip,true),true)
		root.push_input(Touch.contact(1,equip,false),true)
		await process_frame
		assert(client.snapshot().armed==(gear==1))
	var field = client.game.field
	for sex in [0,1]:
		field.stamina({"sex":sex,"portrait":sex*1000,"values":[100,100,25],"limits":[100,100,100]})
		assert(field.portrait==("Male_1" if sex==0 else "Female_1"))
		assert(field.stage.sprites.textures.has(field.portrait))
		for flag in [true,false]:
			field.armed = flag
			field.striking = false
			field.step(0.0)
			var prefix:String = ("" if sex==0 else "Female-")+("MeleeW" if flag else "Free")
			assert(field.action==prefix+"NormalStand")
			for suffix in ["Run","Walk","NormalStand",("Cut" if flag else "Attack")]:
				var clip:Dictionary = field.clips[prefix+suffix]
				assert(clip.poses.size()==int(clip.count)*8)
			field.striking = true
			field.step(0.0)
			assert(field.action==prefix+("Cut" if flag else "Attack"))
			field.step(5.0)
			assert(not field.striking)
	print("PASS both character sets, all eight directions, action timing and portraits")
	print("PASS live HTTP assets, eight headings, multitouch, release, two sets")
	quit()

