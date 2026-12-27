extends SceneTree

class LocalStore:
	var prior := {}

	func previous():
		return prior

	func path(item:Dictionary) -> String:
		return item.url

	func verified(_path:String,_item:Dictionary) -> bool:
		return true

class Transfer extends "res://src/infra/content/updater.gd":
	var doc := {"schema":1,"min_app":1,"max_app":1,"version":"v2","packs":{}}

	func _init():
		store = LocalStore.new()
		for key in ["world","actors"]:
			doc.packs[key] = {"url":key+".zip","group":"required","size":512,"sha256":"1".repeat(64)}
	var requests := []
	var response := 404
	var body := PackedByteArray()
	var web := true

	func browser_manifest() -> bool:
		return web

	func retry_nonce() -> String:
		return "fixture/next"

	func fetch(url:String,_limit:int,_destination:="",progress:Dictionary={}) -> Array:
		if url.ends_with("regions/ui.json"):                       # nguồn này không có bộ hình giao diện
			return []
		requests.append(url)
		progress.response_code = response
		if response!=200:
			return []
		return [body if body else JSON.stringify(doc).to_utf8_buffer()]

	func install(data:Dictionary,_commit:bool,_measure=null) -> bool:
		status = {"phase":"ready","reason":"","version":data.version}
		return true

func _initialize():
	verify.call_deferred()

func check_store_intent():
	const Update = preload("res://src/flow/store_update.gd")
	var accept := {"op":"answer_app_update","accepted":true}
	var cancel := {"op":"answer_app_update","accepted":false}
	var status := {"phase":"error","reason":"app_update","android_store_url":"https://fixture.invalid"}
	var settings := {"android_store_url":"https://play.google.com/store/apps/details?id=invalid.fixture",
		"ios_store_url":"https://apps.apple.com/vn/app/fixture/id1234"}
	var closed := {"quit":true,"store":""}
	assert(Update.answer(settings,"Android",status,accept)=={"quit":true,"store":settings.android_store_url})
	assert(Update.answer(settings,"iOS",status,accept)=={"quit":true,"store":settings.ios_store_url})
	assert(Update.answer(settings,"Web",status,accept)==closed)
	assert(Update.answer(settings,"Android",status,cancel)==closed)
	assert(Update.answer({},"Android",status,accept)==closed)
	assert(not Update.answer(settings,"Android",{},accept))
	assert(not Update.answer(settings,"Android",status,{"op":"retry"}))
	for invalid in [settings.android_store_url+"&url=x","https://play.google.com.fixture.invalid/",
			"http://fixture.invalid",settings.ios_store_url+"#redirect","file:///fixture",0]:
		assert(Update.answer({"android_store_url":invalid},"Android",status,accept)==closed)
		assert(Update.answer({"ios_store_url":invalid},"iOS",status,accept)==closed)

func check_required_app(ui,config:Dictionary):
	check_store_intent()
	var transfer := Transfer.new()
	root.add_child(transfer)
	var supported := transfer.doc.duplicate(true)
	transfer.response = 200
	transfer.doc.min_app = 2
	transfer.doc.max_app = 3
	var panel = ui.client_dialog
	for web in [false,true]:
		transfer.web = web
		for existing in [false,true]:
			transfer.store.prior = supported if existing else {}
			transfer.doc.new_version_hint = "Bản 2 cần thiết" if existing else ""
			transfer.requests.clear()
			await transfer.start(config,null,true)
			var status:Dictionary = transfer.download_status()
			assert(status.phase=="error" and status.reason=="app_update" and not transfer.busy)
			assert(transfer.requests.size()==1 and not status.has("web_retry"))
			assert(status.progress.files==0 and status.minimum==2)
			ui.show_update_status(status)
			assert(panel.visible and not ui.button.visible and not ui.startup.visible and panel.current.title=="Cập nhật ứng dụng")
			assert(panel.current.content.contains("2") and panel.accept.visible and panel.cancel.visible)
			if existing:
				assert(panel.current.content=="Bản 2 cần thiết")
			panel.reply(existing)
			var event:Dictionary = panel.events.pop_back()
			assert(event=={"op":"answer_app_update","accepted":existing})
			assert(preload("res://src/flow/session_rules.gd").new().decide(event)=="answer_app_update")
			assert(transfer.requests.size()==1)
	# A bad response cannot force an update or disable the verified install.
	var invalid := [{"schema":9},{"max_app":1},{"min_app":"2"},{"packs":{}},
			{"loading":{"url":"loading.png"}},{"loading":"broken"},{"loading":null,"min_app":1}]
	for sign in ["+","-"]:
		var digest:String = sign+"a".repeat(63)
		var packs:Dictionary = transfer.doc.packs.duplicate(true)
		packs.world.sha256 = digest
		invalid.append({"packs":packs})
		var image := {"url":"loading.png","size":512,"md5":"B".repeat(32),"sha256":"A".repeat(64)}
		assert(preload("res://src/infra/content/startup_image.gd").valid(image))
		invalid.append({"loading":image.merged({"sha256":digest},true)})
		invalid.append({"loading":image.merged({"md5":digest.left(32)},true)})
		assert(not preload("res://src/infra/content/region.gd").item({"sha256":digest,"size":512,
			"url":"regions/"+digest+".zip"}))
	for bad in invalid:
		var original := transfer.doc
		transfer.doc = original.merged(bad,true)
		await transfer.start(config,null,true)
		assert(transfer.status.phase=="ready" and transfer.status.reason=="catalog")
		transfer.doc = original
	transfer.response = 0
	await transfer.start(config,null,true)
	assert(transfer.status.phase=="ready" and transfer.status.reason=="catalog")
	transfer.response = 200
	transfer.doc.min_app = 1
	transfer.doc.max_app = 1
	await transfer.start(config,null,true)
	assert(transfer.status.phase=="ready" and transfer.status.reason=="")
	transfer.free()

func check_catalog_bytes(config:Dictionary):
	var client := Transfer.new()
	root.add_child(client)
	client.response = 200
	var document := JSON.stringify(client.doc).to_utf8_buffer()
	var marker := PackedByteArray([239,187,191])
	for prefix in [PackedByteArray(),marker,marker+marker]:
		client.body = prefix+document
		await client.start(config,null,true)
		assert(client.status.phase=="ready" and client.status.reason=="")
	client.store.prior = client.doc
	for broken in ["{".to_utf8_buffer(),document+PackedByteArray([0,1]),marker]:
		client.body = broken
		await client.start(config,null,true)
		assert(client.status.phase=="ready" and client.status.reason=="catalog")
	client.store.prior = {}
	await client.start(config,null,true)
	assert(client.status.phase=="error" and client.status.web_retry)
	client.free()
	print("PASS catalog byte order marks, malformed input and previous manifest fallback")

func verify():
	var ui := preload("res://src/ui/view.gd").new()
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
	assert(panel.visible and not ui.button.visible and panel.current.title=="Lỗi nghiêm trọng" and panel.current.ok=={"op":"retry"})
	panel.reply(true)
	assert(not panel.visible and panel.events.pop_back()=={"op":"retry"})
	await transfer.start(config,null,true)
	assert(transfer.requests.back()==PATH)
	transfer.free()
	await check_catalog_bytes(config)
	await check_required_app(ui,config)
	ui.free()
	print("PASS catalog retry after explicit browser confirmation")
	quit()
