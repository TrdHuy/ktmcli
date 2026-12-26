# Lớp giao diện, nhịp khung hình, sổ nhiệm vụ, tiếng nút và nhạc.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_bars,
		check_music,
		check_overlays,
		check_timing,
		check_popup_visibility,
		check_timers,
		check_book,
		check_clicks,
		check_press,
		check_caption]

func pack_cases() -> Array[Callable]:
	return [check_audio]

func check_overlays():
	var canvas = preload("res://src/ui/canvas.gd").new()
	root.add_child(canvas)
	preload("res://tests/canvas.gd").check(canvas)
	canvas.free()
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	var notices = ui.notifications
	notices.layout(Vector2(1280,720))
	for i in 5:
		notices.push("Thông báo %d"%i)
	assert(notices.messages.size()==4 and notices.messages[0].node.text=="Thông báo 1")
	notices.action_top = 590
	notices._process(5.0)
	for row in notices.messages:
		assert(row.node.get_rect().end.y<=notices.action_top-8)
	notices.action_top = INF
	assert(notices.messages[0].node.modulate.a==1)
	notices._process(1)
	assert(is_equal_approx(notices.messages[0].node.modulate.a,0.5))
	notices.broadcast("<color=red>One</color>")
	notices.broadcast("Two")
	notices._process(1)
	assert(notices.messages.is_empty() and notices.caption.get_parsed_text()=="One")
	notices._process(8)
	assert(notices.gap==2)
	notices._process(1.9)
	assert(notices.caption.get_parsed_text()=="One")
	notices._process(.11)
	assert(notices.caption.get_parsed_text()=="Two")
	notices.reset()
	assert(not notices.is_processing() and not notices.marquee.visible)
	var buttons := [ui.nearby.launch,ui.agenda.open,ui.skill_tree.launch,ui.tokens.launch,ui.welfare.launch,ui.guild.launch,
		ui.settings.launch,ui.family.launch,ui.friends.launch,ui.mail.launch,ui.prayer.launch,
		ui.crafting.launch,ui.profile.launch,ui.book.launch,ui.shells.launch,ui.mount,ui.auto_panel.launch,ui.team.launcher]
	for i in buttons.size():
		for j in i:
			assert(not buttons[i].get_global_rect().intersects(buttons[j].get_global_rect()),buttons[i].text+" / "+buttons[j].text)
	for child in [ui.tokens.order,ui.guild.list,ui.guild.board,ui.guild.land,ui.guild.prompt]:
		assert(child.get_theme_stylebox("panel").bg_color.a==1.0)
	ui.settings.show()
	for window in [ui.people,ui.team,ui.chat,ui.agenda]:
		window.show()
	for panel in [ui.people.panel,ui.team.panel,ui.team.dialog,ui.agenda.panel,ui.chat.panel]:
		panel.show()
		assert(not ui.top_functions.visible and not ui.team.launcher.visible)
		assert(not ui.chat.preview.visible and not ui.agenda.open.visible)
		assert(panel.get_theme_stylebox("panel").bg_color.a==1.0)
		panel.hide()
		assert(ui.top_functions.visible and ui.chat.preview.visible)
		assert(not ui.people.launch.visible and not ui.welfare.launch.visible)
	ui.free()
	print("PASS overlay visibility and opaque panels")

func check_timing():
	var timer = preload("res://src/infra/network/timing.gd").new()
	assert(not timer.due(23,50000))
	timer.enter(123)
	assert(not timer.due(23,10122) and timer.due(23,10123))
	assert(not timer.due(23,10124) and timer.due(23,45124))
	assert(not timer.due(23,45124) and not timer.due(23,55123))
	timer.enter(50100)
	assert(not timer.due(23,60099) and timer.due(23,60100))
	timer.enter(123)
	assert(not timer.position_due(922) and timer.position_due(923) and not timer.position_due(924))
	assert(timer.sample(9,2122,4000).is_empty())
	assert(timer.sample(9,2123,4000)=="9:0:0")
	timer.received(613,2123)
	assert(timer.displayed==20 and timer.waiting==0)
	assert(timer.sample(9,4131,6010)=="9:2008:2010")
	assert(timer.label(14131)==9999)
	timer.received(613,14132)
	assert(timer.label(14133)==10001)
	for command in [23,107,112,114]:
		timer.sent(command,60000)
		timer.received(command,60021)
		assert(timer.half_trip==10)
	var ui = preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	for ms in [300,301,800,801]:
		ui.network_info(ms,1,60.0,74)
		assert(ui.network.caption.text.begins_with("Ping: %dms"%ms))
		assert(ui.network.caption.modulate.is_equal_approx(Color("17e43e" if ms==300 else ("ff0000" if ms==801 else "fac60d"))))
	assert(ui.network.battery.value==74 and ui.network.caption.text.contains("FPS: 60.0"))
	ui.network_info(801,2,45.0,-1)
	assert(ui.network.battery.value==0 and ui.network.caption.text.contains("FPS: 45.0") and not ui.network.caption.text.contains("%"))
	var meter = preload("res://src/infra/frame_rate.gd").new()
	meter.record(16,0.25)
	assert(meter.fps==64.0)
	meter.record(17,0.3)
	assert(is_equal_approx(meter.fps,20.0) and timer.samples==2)
	preload("res://tests/ping.gd").check(preload("res://src/infra/network/driver.gd").new(),ui)
	ui.network_info(-1,0,0,-1)
	assert(not ui.network.visible)
	ui.free()
	print("PASS position timer, ping, timeout clock and text colors")

func check_popup_visibility():
	var screen = preload("res://src/ui/view.gd").new()
	root.add_child(screen)
	screen.hud.show()
	screen.auto_panel.show()
	screen.hud.popup.show()
	assert(not screen.auto_panel.launch.visible and not screen.settings.launch.visible)
	screen.hud.popup.hide()
	assert(screen.auto_panel.launch.visible)
	screen.free()

func check_book():
	var tasks = preload("res://src/game/tasks.gd").new()
	var row := {"ID":100,"Title":"Quest","TaskClass":0,"PrevTask":-1,"NextTask":100,"MinLevel":9,
		"MaxLevel":-1,"DoingTalk":"Test","Taskaward":"5,3#x,1#8,4#2#5,1#5,4,1","Experienceaward":2000,
		"Bac":0,"BacKhoa":100,"DongKhoa":0,"TargetType":0}
	tasks.start({"100":row},[{1:4,2:100,3:0}],[])
	var items := {"5":{"Name":"Item","Icon":"test","IconBundleDir":"a"}}
	assert(tasks.chain(0).size()==1 and not tasks.chain(5))
	var data:Dictionary = tasks.detail(100,9,items,{})
	assert(data.items.size()==3 and data.items[0].quantity==3 and data.progress=="1/1")
	assert(data.rewards=="Kinh nghiệm: 2.000, Bạc khóa: 100" and data.eligible)
	assert(not tasks.detail(100,8,items,{}).eligible)
	assert(tasks.money(100020003)=="1 Ức 2 Vạn 3")
	var view = preload("res://src/ui/quest_book.gd").new()
	root.add_child(view)
	view.show()
	view.show_list(tasks.chain(0))
	for pair in [[1.0,1],[0.65,1],[0.55,3]]:
		var detail := data.duplicate(true)
		detail.items.resize(pair[1])
		detail.text = "Gặp <color=#FFCC00>Bạch Thu</color> [b]ở <color=red>thôn</color>"
		view.scale = Vector2.ONE*pair[0]
		view.show_detail(detail)
		await process_frame
		await process_frame
		assert(view.icons.get_child_count()==pair[1])
		assert(view.story.get_parsed_text()=="Gặp Bạch Thu [b]ở thôn")
		assert(view.story.text.contains("[color=#FFCC00]Bạch Thu[/color]"))
		assert(preload("res://src/ui/markup.gd").colors("<color=#00CC00>X")=="[color=#00CC00]X[/color]")
		var edge := -INF
		for icon in view.icons.get_children():
			var box:Rect2 = icon.get_global_rect()
			assert(box.size.x>0 and box.size.y>0 and box.position.x>edge)
			assert(box.position.y>=view.awards.get_global_rect().end.y)
			edge = box.end.x
	view.cancel()
	assert(view.events.back()=={"op":"abandon","id":100,"db":4})
	view.free()
	print("PASS quest reward layout 100%, 65%, 55%, currency and cyclic chain")

func check_clicks():
	var clicks = preload("res://src/ui/button_audio.gd").new()
	var button := Button.new()
	button.size = Vector2(160,90)
	root.add_child(button)
	root.add_child(clicks)
	var received := []
	button.pressed.connect(func(): received.append(1))
	await process_frame
	button.pressed.emit()
	assert(clicks.take()==0 and received.size()==1)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(20,20)
	root.push_input(move,true)
	for cancelled in [true,false]:
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = move.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.canceled = cancelled and not down
			root.push_input(event,true)
		assert(clicks.take()==int(not cancelled))
	for cancelled in [true,false]:
		for down in [true,false]:
			var tap := InputEventScreenTouch.new()
			tap.position = move.position
			tap.pressed = down
			tap.canceled = cancelled and not down
			root.push_input(tap,true)
		assert(clicks.take()==int(not cancelled))
	for down in [true,false]:
		button.grab_focus()
		var submit := InputEventAction.new()
		submit.action = "ui_accept"
		submit.pressed = down
		root.push_input(submit,true)
	assert(clicks.take()==1)
	assert(received.size()==4)
	button.disabled = true
	clicks.observe(button)
	button.pressed.emit()
	assert(clicks.take()==0)
	clicks.free()
	button.free()

func check_press():
	var button = preload("res://src/ui/bag_close.gd").new()
	root.add_child(button)
	button.size = Vector2(110,52)
	button.button_down.emit()
	await button.tween.finished
	assert(button.graphic.scale.is_equal_approx(Vector2(0.9,0.9)) and button.size==Vector2(110,52))
	button.mouse_exited.emit()
	await button.tween.finished
	assert(button.graphic.scale==Vector2.ONE)
	button.mouse_entered.emit()
	await button.tween.finished
	assert(button.graphic.scale.x<1.0)
	button.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(button.graphic.scale==Vector2.ONE and not button.held)
	button.button_down.emit()
	button.button_up.emit()
	await button.tween.finished
	assert(button.graphic.scale==Vector2.ONE)
	button.free()

func check_timers():
	preload("res://tests/timed_effects.gd").check(preload("res://src/game/magic.gd").new(),preload("res://src/infra/network/duel.gd").new(),preload("res://src/infra/network/welfare.gd").new())
	preload("res://tests/frame_tasks.gd").check(preload("res://src/ui/frame_tasks.gd").new())
	var jobs = preload("res://src/game/stage/timers.gd").new()
	jobs.once("turn",0,10)
	jobs.once("turn",7,10)
	assert(jobs.advance("turn",10)==jobs.WAITING)
	assert(jobs.advance("turn",17)==jobs.DONE)
	assert(jobs.advance("turn",18)==jobs.WAITING)
	jobs.repeat("turn",18,0.5,200)
	assert(jobs.advance("turn",18)==jobs.TICK)
	assert(jobs.advance("turn",600)==jobs.TICK)
	assert(jobs.advance("turn",600)==jobs.WAITING)
	assert(jobs.advance("turn",800)==jobs.TICK)
	assert(jobs.advance("turn",1000)==jobs.DONE)
	jobs.once("cancel",1000,20)
	jobs.cancel("cancel")
	assert(jobs.advance("cancel",1020)==jobs.WAITING)

func check_audio():
	await preload("res://tests/effect_animation.gd").check_loading(root,preload("res://src/infra/content/updater.gd"),
		preload("res://src/infra/content/actor_animation.gd"),preload("res://tests/offline_maps.gd"))
	await preload("res://tests/actor_animation.gd").run(root,preload("res://src/infra/content/actor_animation.gd"),
		preload("res://src/infra/content/updater.gd"),preload("res://src/game/field.gd"),
		preload("res://src/infra/services.gd"))
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var sounds = await preload("res://tests/actor_animation.gd").check_sounds(archive,
		preload("res://src/infra/content/actor_animation.gd"),preload("res://src/game/presentation.gd"))
	preload("res://tests/equipment_glow.gd").check_hammer(archive,preload("res://src/game/presentation.gd"),preload("res://src/game/stage/equipment_glow.gd"))
	var rules:Dictionary = JSON.parse_string(archive.read_file("tables.json").get_string_from_utf8()).rules
	assert(rules.size()==196 and rules.values().filter(func(row): return row.FreePK).size()==47)
	archive.close()
	assert(sounds.size()==22 and sounds.has("click"))
	preload("res://tests/actor_animation.gd").check_actor_cues(root,preload("res://src/game/field.gd"),preload("res://src/infra/services.gd"),sounds)
	var services = preload("res://src/infra/services.gd").new()
	root.add_child(services)
	services.speakers.button.stream = sounds.click
	services.speakers.click(0)
	assert(not services.speakers.button.playing)
	services.speakers.click(35)
	assert(services.speakers.button.playing and is_equal_approx(services.speakers.button.volume_linear,0.35))
	var crowd = preload("res://src/game/stage/crowd.gd").new()
	var row := {"portal":false,"key":"9/2/attack1","actor":[490,9,true],"phase":0.0}
	crowd.clips[row.key] = {"frames":[1,2],"sound":sounds.sm001}
	services.speakers.units.sync(crowd.sounds([row],0),35)
	var source = services.speakers.units.live[row.actor].source
	assert(source.playing and is_equal_approx(source.volume_linear,0.35))
	source.stop()
	services.speakers.units.sync(crowd.sounds([row],0),35)
	assert(not source.playing)
	row.phase = 0.7
	services.speakers.units.sync(crowd.sounds([row],0),35)
	row.phase = 0.0
	services.speakers.units.sync(crowd.sounds([row],0),35)
	assert(source.playing)
	services.speakers.units.sync({},35)
	assert(not services.speakers.units.live and not source.playing)
	services.speakers.click(150)
	assert(is_equal_approx(services.speakers.button.volume_linear,1.0))
	services.free()
	var player = preload("res://src/infra/content/voice.gd").new()
	root.add_child(player)
	player.bind(sounds)
	player.advance("FreeWalk",0,"sm001")
	assert(player.playing and player.stream==sounds.sm001)
	player.bind(sounds)
	assert(not player.playing and player.stream==null and not player.pose)
	player.advance("FreeWalk",0,"sm001")
	assert(player.playing)
	player.stop()
	player.advance("FreeWalk",0,"sm001")
	assert(not player.playing)
	player.advance("FreeWalk",1,"sm001")
	assert(player.playing)
	player.advance("RidePuncture",0,"sb004")
	assert(not player.playing and player.stream==null)
	player.free()
	await create_timer(0.15).timeout
	print("PASS character audio 21, loop boundary and missing cue")

func check_music():
	var player = preload("res://src/infra/content/music.gd").new()
	root.add_child(player)
	var clip := AudioStreamWAV.new()
	clip.data = PackedByteArray([0,0,0,0])
	player.change(clip)
	for i in 8:
		player.poll(1.0)
	assert(not player.playing)
	player.poll(1.0)
	assert(player.playing)
	player.stop()
	player.poll(20.0)
	assert(not player.playing and player.silent==1)
	for i in 9:
		player.poll(1.0)
	assert(player.playing)
	player.change(null)
	assert(not player.playing and player.silent==0)
	player.free()

func check_bars():
	preload("res://tests/top_functions.gd").run(root,preload("res://src/ui/top_functions.gd"),preload("res://src/infra/network/proto.gd"))
	preload("res://tests/radar.gd").run(root,preload("res://src/game/radar.gd"),preload("res://src/ui/radar.gd").new())
	preload("res://tests/bottom_bar.gd").run(root,preload("res://src/ui/bottom_bar.gd").new())
	preload("res://tests/control_buttons.gd").mock(root,preload("res://src/ui/view.gd").new(),
		preload("res://src/infra/network/session.gd"),AidTransport,preload("res://tests/social_wire.gd"))

func check_caption():
	var caption = preload("res://src/ui/decoration_text.gd").new()
	root.add_child(caption)
	preload("res://tests/decoration_text.gd").check(caption)
	caption.free()
