extends SceneTree

class Transfer extends "res://src/infra/content/updater.gd":
	var responses := []
	var requests := 0

	func ensure(_item:Dictionary,progress:Dictionary={}) -> bool:
		requests += 1
		progress.response_code = responses.pop_front()
		return progress.response_code==200

func _initialize():
	verify.call_deferred()

func shared_progress(ui):
	var updater = preload("res://src/infra/content/updater.gd").new()
	root.add_child(updater)
	var item := {"url":"actors.zip","size":128,"sha256":"fixture"}
	var display = preload("res://src/infra/content/resource_request.gd").Progress.new()
	display.report(1000,64,128)
	var owner := {"url":item.url,"size":item.size,"progress":{"request":display},"done":false,"ok":false}
	updater.fetching[item.sha256] = owner
	updater.status.phase = "loading actors"
	updater.meter.plan([item])
	updater.meter.begin(item,0)
	verify_waiter.call_deferred(updater,owner,ui)
	assert(not await updater.ensure(item,updater.meter.transfer))
	assert(not updater.meter.transfer.has("waiting_bytes"))
	updater.meter.plan([item])
	ui.show_update_status(updater.download_status())
	assert(ui.startup.lines[2].text=="Tiến độ: 0% | Tốc độ: 0B/s")
	updater.free()

func verify_waiter(updater,owner,ui):
	owner.done = true
	var info:Dictionary = updater.meter.snapshot(1000)
	ui.show_update_status({"phase":"loading actors","progress":info,"reason":"","version":""})
	assert(ui.startup.lines[2].text=="Tiến độ: 50% | Tốc độ: 64B/s")
	assert(info.done==64 and info.complete==0)

func verify():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	await shared_progress(ui)
	var transfer := Transfer.new()
	root.add_child(transfer)
	var item := {"url":"actors.zip","size":128}
	transfer.status = {"phase":"loading actors","version":"","reason":""}
	transfer.meter.plan([item])
	transfer.responses = [503,200]
	Engine.time_scale = 20
	run_transfer(transfer,item)
	var notice = ui.client_dialog
	ui.show_update_status(transfer.download_status())
	assert(notice.visible and notice.current.title=="Lỗi tải tài nguyên")
	assert("actors.zip" in notice.current.content and "1/5" in notice.current.content)
	assert(not notice.accept.visible and not notice.cancel.visible)
	notice.reply(true)
	assert(notice.visible and notice.events.is_empty())
	await transfer_done
	Engine.time_scale = 1
	ui.show_update_status(transfer.download_status())
	assert(not notice.visible and transfer.requests==2)
	transfer.responses = [404]
	assert(not await transfer.required_pack(item))
	assert(transfer.requests==3 and not transfer.status.has("pack_retry"))
	transfer.status = {"phase":"error","version":"","reason":"missing_pack"}
	ui.show_update_status(transfer.download_status())
	assert(notice.visible and notice.accept.visible and not notice.cancel.visible)
	assert("actors.zip" in notice.current.content and not ui.button.visible)
	notice.reply(true)
	assert(notice.events==[{"op":"retry"}])
	assert(preload("res://src/flow/session_rules.gd").new().decide(notice.events[0])=="retry")
	ui.free()
	transfer.free()
	print("PASS download notice on retry, success and missing pack")
	quit()

signal transfer_done

func run_transfer(transfer:Transfer,item:Dictionary):
	assert(await transfer.required_pack(item))
	transfer_done.emit()
