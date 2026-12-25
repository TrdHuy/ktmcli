extends SceneTree

class LocalStore:
	var prior := {}

	func previous():
		return prior

	func path(item:Dictionary) -> String:
		return item.url

	func verified(_path:String,_item:Dictionary) -> bool:
		return false

class Transfer extends "res://src/infra/content/updater.gd":
	var doc := {"schema":1,"min_app":1,"max_app":1,"version":"v2","packs":{}}
	var requests := 0
	var offline := false
	var response := 503

	func _init():
		store = LocalStore.new()
		for key in ["world","actors"]:
			doc.packs[key] = {"url":key+".zip","group":"required","size":512,"sha256":"1".repeat(64)}

	func fetch(_url:String,_limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		return [] if offline else [JSON.stringify(doc).to_utf8_buffer()]

	func ensure(_item:Dictionary,progress:Dictionary={}) -> bool:
		requests += 1
		progress.response_code = response
		return false

	func install(old:Dictionary,commit:bool,_measure=null) -> bool:
		assert(not commit and old.version=="v1")
		status = {"phase":"ready","reason":"","version":old.version}
		return true

func _initialize():
	verify.call_deferred()

func verify():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	var panel = ui.client_dialog
	var transfer := Transfer.new()
	root.add_child(transfer)
	var config := {"origin":"","app_version":1}
	transfer.offline = true
	await transfer.start(config)
	ui.show_update_status(transfer.download_status())
	assert(transfer.status.reason=="catalog" and transfer.requests==0)
	assert(panel.visible and not ui.button.visible and panel.current.title=="Lỗi nghiêm trọng" and panel.current.ok=={"op":"retry"})
	panel.reply(true)
	assert(not panel.visible and panel.events.pop_back()=={"op":"retry"})
	transfer.offline = false
	Engine.time_scale = 100
	await transfer.start(config)
	assert(transfer.requests==6 and transfer.status.reason=="pack_exhausted" and not transfer.busy)
	ui.show_update_status(transfer.download_status())
	assert(not ui.button.visible and panel.visible and panel.accept.visible and not panel.cancel.visible)
	assert("world.zip" in panel.current.content and "đã thử 6 lần" in panel.current.content)
	panel.reply(false)
	assert(panel.visible and not panel.events)
	panel.reply(true)
	assert(not panel.visible and panel.events.pop_front()=={"op":"retry"})
	transfer.store.prior = transfer.doc.duplicate(true)
	transfer.store.prior.version = "v1"
	transfer.requests = 0
	transfer.response = 0
	await transfer.start(config)
	Engine.time_scale = 1
	assert(transfer.requests==6 and transfer.status.phase=="ready" and transfer.status.version=="v1")
	assert(transfer.status.reason=="verification world")
	ui.show_update_status(transfer.download_status())
	assert(not panel.visible)
	ui.show_update_status({"phase":"error","reason":"browser_storage"})
	assert(panel.visible and "lưu" in panel.current.title and not ui.button.visible)
	panel.reply(true)
	assert(panel.events.pop_front()=={"op":"retry"})
	ui.free()
	transfer.free()
	print("PASS exhausted transfers, offline catalog, cache fallback and storage retry")
	quit()
