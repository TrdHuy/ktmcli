extends SceneTree

const Harness = preload("test_advertise_item.gd")

class Transfer extends "res://src/infra/content/updater.gd":
	signal release
	var calls := 0
	var complete := false
	var received := 25

	func get_downloaded_bytes() -> int:
		return received

	func ensure_file(_item:Dictionary,progress:Dictionary={}) -> bool:
		if complete:
			return true
		calls += 1
		progress.request = self
		await release
		progress.erase("request")
		complete = true
		return true

func _initialize():
	verify.call_deferred()

func verify():
	var scene := Harness.Scene.new()
	root.add_child(scene)
	var transfer := Transfer.new()
	root.add_child(transfer)
	await check_shared(transfer,scene.infra.services)
	transfer.free()
	check_retry_dialog(scene)
	check_queue(scene)
	check_notification(scene.infra.services)
	await check_failures()
	scene.free()
	print("PASS map download")
	quit()

func wait_for(updater:Transfer,progress:Dictionary):
	progress.finished = await updater.ensure({"sha256":"a","size":75},progress)

func check_shared(transfer:Transfer,infra):
	var owner := {"done":20,"total":95}
	var foreground := {"name":"A","done":25,"total":100,"actors":false}
	infra.loading = foreground
	wait_for(transfer,owner)
	wait_for(transfer,foreground)
	assert(transfer.calls==1 and not foreground.has("finished"))
	assert(infra.loading_status().percent==50)
	transfer.received = 55
	await process_frame
	assert(infra.loading_status().percent==80)
	transfer.release.emit()
	await process_frame
	assert(foreground.finished and owner.finished and transfer.calls==1)
	assert(not transfer.fetching and not owner.has("request") and infra.loading_status().percent==25)

	const Retry = preload("res://src/infra/content/map_retry.gd")
	foreground.stage = "complete"
	for attempt in range(1,6):
		assert(Retry.retry(foreground,9,attempt,5,true)==(attempt<5))
		if attempt<5:
			assert("giải nén" in infra.loading_status().message)
	assert("5 lần" in foreground.map_error and not foreground.has("retry_message"))
	infra.loading = {}

func check_retry_dialog(scene):
	const Retry = preload("res://src/infra/content/map_retry.gd")
	var dialog = scene.view.client_dialog
	var services = scene.infra.services
	var transfer := {"name":"X","actors":false,"total":100,"done":0}
	services.loading = transfer
	for unpack in [false,true]:
		assert(Retry.retry(transfer,9,1,5,unpack))
		scene.enter_phase("loading_region")
		assert(dialog.visible and dialog.current.key=="map_retry")
		assert(dialog.current.title==("Lỗi giải nén" if unpack else "Lỗi tải tài nguyên"))
		assert(dialog.current.content.contains("1/5") and not dialog.accept.visible and not dialog.cancel.visible)
		dialog.reply(true)
		assert(dialog.visible and not dialog.events)
		transfer.erase("retry_message")
		scene.enter_phase("loading_region")
		assert(not dialog.visible)
	assert(Retry.retry(transfer,9,2,5))
	scene.enter_phase("loading_region")
	assert(dialog.current.content.contains("2/5"))
	scene.enter_phase("playing")
	assert(not dialog.visible)
	# Hộp khác đang mở thì câu báo thử lại đợi, và không đóng hộp đó khi hết lỗi.
	scene.enter_phase("loading_region")
	dialog.present(preload("res://src/flow/client_dialog.gd").message("Khác","Thông báo",{}))
	transfer.erase("retry_message")
	scene.take_frame()
	assert(Retry.retry(transfer,9,3,5))
	scene.take_frame()
	assert(dialog.visible and dialog.current.content=="Khác")
	transfer.erase("retry_message")
	scene.take_frame()
	assert(dialog.visible and dialog.current.content=="Khác")
	dialog.dismiss()
	services.loading = {}
	scene.enter_phase("playing")

func change(scene,phase:String):
	var data := {"phase":phase,"role":7,"enabled":true,"name":"Test","bonus_updates":[]}
	scene.view.show_session(data)

func check_queue(scene):
	var panel = scene.view.resource_bonus
	var files := [{"id":11,"name":"A","size":100},{"id":13,"name":"B","size":50}]
	change(scene,"playing")
	panel.receive({1:true},files)
	panel.start()
	var first:Dictionary = panel.events.pop_front()
	panel.progress(first.token,40)
	panel.box.hide()
	change(scene,"loading_region")
	assert(not panel.visible and panel.state.phase=="loading" and panel.state.percent==40)
	panel.finish(first.token,"ok")
	assert(panel.state.completed==1)
	assert(not scene.view.drain())
	change(scene,"playing")
	assert(panel.visible and not panel.box.visible)
	var second:Dictionary = scene.view.drain().pop_front()
	assert(second.id==13 and second.token!=first.token)
	change(scene,"loading_region")
	panel.finish(second.token,"download")
	assert(not panel.prompt.dialog.visible and not scene.view.drain())
	change(scene,"playing")
	assert(panel.prompt.dialog.visible)
	assert(panel.prompt.dialog.cancel.visible)
	panel.prompt.dialog.accept.pressed.emit()
	var retry:Dictionary = scene.view.drain().pop_front()
	assert(retry.id==13 and panel.state.completed==1)
	change(scene,"loading_region")
	change(scene,"lost")
	panel.finish(retry.token)
	assert(not panel.visible and panel.state.phase=="closed" and not panel.events)

class Refused extends "res://src/infra/content/updater.gd":
	var replies := []
	var attempts := []
	func fetch(_url:String,_limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		var doc := {"map":9,"side":128,"bounds":[1,1,3,4]}
		for part in ["grid","images"]:
			var digest := ("a" if part=="grid" else "b").repeat(64)
			doc[part] = {"size":16,"url":"regions/"+digest+".zip","sha256":digest}
		return [JSON.stringify(doc).to_utf8_buffer()]

	func ensure_file(item:Dictionary,progress:Dictionary={}) -> bool:
		attempts.append(item.sha256)
		progress.response_code = replies.pop_front()
		return progress.response_code==200

func check_failures():
	var updater := Refused.new()
	root.add_child(updater)
	updater.active = {"version":1}
	updater.settings = {"origin":""}
	var definition := {"HorizontalCount":1,"VerticalCount":1}
	var progress := {}
	updater.replies = [200,404]
	assert(not await updater.load_region(9,definition,progress))
	assert(progress.response_code==404 and updater.attempts.size()==2 and not updater.busy)
	updater.attempts.clear()
	updater.replies = [500,500,500,500,500,500]
	var prior := Engine.time_scale
	Engine.time_scale = 120
	var result:Dictionary = await updater.load_region(9,definition,progress)
	Engine.time_scale = prior
	assert(not result and progress.response_code==500 and updater.attempts.size()==6)
	assert(not updater.fetching and not updater.busy)
	assert("6 lần" in progress.map_error and not progress.has("retry_message"))
	var session := preload("res://src/infra/network/session.gd").new()
	root.add_child(session)
	session.phase = "loading_region"
	await session.finish_region(false,false,progress.map_error)
	assert(session.phase=="resource_error" and session.driver.failure==progress.map_error)
	var dialog := preload("res://src/flow/client_dialog.gd").session(session.phase,session.driver.failure)
	assert(dialog.ok.op=="exit_game" and dialog.title=="Lỗi tải tài nguyên")
	session.phase = "loading_region"
	assert(not preload("res://src/infra/content/map_retry.gd").retry(progress,9,5,5,true))
	await session.finish_region(false,false,progress.map_error,progress.map_title)
	dialog = preload("res://src/flow/client_dialog.gd").session(session.phase,session.driver.failure,session.driver.failure_title)
	assert(dialog.title=="Lỗi giải nén" and dialog.ok.op=="exit_game")
	session.phase = "loading_region"
	await session.finish_region(false)
	assert(session.phase=="lost")
	session.free()
	updater.free()

func check_notification(service):
	var driver = service.gateway.link.driver
	driver.character = driver.Proto.initial("role_data")
	driver.character[1] = 7
	driver.role_id = 7
	driver.active = true
	driver.transfer = true
	var packet := preload("res://tests/social_wire.gd").frame(50071,driver.Proto.encode("bonus_download",{1:true}))
	driver.ingest(packet)
	var state:Dictionary = service.gateway.link.snapshot()
	assert(state.phase=="loading_region" and not state.bonus_updates)
	service.gateway.link.phase = "playing"
	state = service.gateway.link.snapshot()
	assert(state.bonus_updates.size()==1 and state.bonus_updates[0][1])
	assert(not service.gateway.link.snapshot().bonus_updates)
