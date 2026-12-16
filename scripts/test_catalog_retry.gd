extends SceneTree

class LocalStore:
	var prior := {}

	func previous():
		return prior

	func path(item:Dictionary) -> String:
		return item.url

	func verified(_path:String,_item:Dictionary) -> bool:
		return true

class Transfer extends "res://infra/content/updater.gd":
	var doc := {"schema":1,"min_app":1,"max_app":1,"version":"v2","packs":{}}

	func _init():
		store = LocalStore.new()
		for key in ["world","actors"]:
			doc.packs[key] = {"url":key+".zip","group":"required","size":512,"sha256":"1".repeat(64)}
	var requests := []
	var response := 404
	var web := true

	func browser_manifest() -> bool:
		return web

	func retry_nonce() -> String:
		return "fixture/next"

	func fetch(url:String,_limit:int,_destination:="",progress:Dictionary={}) -> Array:
		requests.append(url)
		progress.response_code = response
		if response!=200:
			return []
		return [JSON.stringify(doc).to_utf8_buffer()]

	func install(data:Dictionary,_commit:bool,_measure=null) -> bool:
		status = {"phase":"ready","reason":"","version":data.version}
		return true

func _initialize():
	verify.call_deferred()

func verify():
	var ui := preload("res://ui/view.gd").new()
	root.add_child(ui)
	ui.layout(Vector2(1280,720))
	var panel = ui.client_dialog
	var transfer := Transfer.new()
	root.add_child(transfer)
	var config := {"origin":"https://fixture.invalid/","app_version":1}
	const PATH = "https://fixture.invalid/catalog.json"
	await transfer.start(config,null,true)
	ui.show_update_status(transfer.download_status())
	assert(transfer.status.phase=="error" and transfer.status.response_code==404)
	assert(transfer.requests==[PATH] and not transfer.busy)
	assert(panel.visible and not ui.button.visible and panel.current.content.contains("Đồng ý"))
	panel.frame.accept.pressed.emit()
	assert(panel.events==[{"op":"retry"}] and transfer.requests==[PATH])
	transfer.response = 200
	await transfer.start(config,null,true)
	ui.show_update_status(transfer.download_status())
	assert(transfer.requests==[PATH,PATH+"?retry=fixture%2Fnext"])
	assert(transfer.status.phase=="ready" and not panel.visible)
	transfer.response = 0
	await transfer.start(config,null,true)
	assert(transfer.status.phase=="error" and transfer.requests.back()==PATH)
	transfer.store.prior = transfer.doc
	await transfer.start(config,null,true)
	assert(transfer.status.phase=="ready" and not transfer.status.has("web_retry"))
	transfer.store.prior = {}
	transfer.web = false
	await transfer.start(config,null,true)
	ui.show_update_status(transfer.download_status())
	assert(not panel.visible and ui.button.visible and ui.button.text=="Thử lại")
	await transfer.start(config,null,true)
	assert(transfer.requests.back()==PATH)
	transfer.free()
	ui.free()
	print("PASS catalog retry after explicit browser confirmation")
	quit()
