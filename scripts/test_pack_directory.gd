extends SceneTree

const Notice = preload("res://src/ui/download_notice.gd")

class Store:
	var root := ""
	var prior := {}
	func previous():
		return prior
	func path(item:Dictionary):
		return root.path_join(item.sha256+".zip")
	func verified(file:String,item:Dictionary):
		return preload("res://src/infra/content/bundle_index.gd").matches(file,item.sha256,int(item.size))

class DelayedCache:
	var deadline := 0
	var saving := false
	signal saved

	func acquire(_tree,_item,_path):
		deadline = Time.get_ticks_msec()+10000
		return false

	func release(_tree,verified:bool):
		if verified:
			saving = true
			await saved
			saving = false

class Offline extends "res://src/infra/content/updater.gd":
	var doc := {"schema":1,"min_app":1,"max_app":1,"version":"v2","packs":{}}
	var body := PackedByteArray()
	var requests := 0
	var retries := []
	var activated := false
	var cache := DelayedCache.new()

	func pack_cache():
		return cache

	func fetch(url:String,_limit:int,destination:="",_progress:Dictionary={}) -> Array:
		if url=="catalog.json":
			return [JSON.stringify(doc).to_utf8_buffer()]
		if url.ends_with("regions/ui.json"):                       # nguồn này không có bộ hình giao diện
			return []
		assert(url=="world.zip" and destination.ends_with(".part"))
		requests += 1
		var output := FileAccess.open(destination,FileAccess.WRITE)
		output.store_buffer(body)
		output.close()
		return [true]

	func install(candidate:Dictionary,commit:bool,_measure=null) -> bool:
		assert(commit or candidate.version=="v1")
		activated = commit
		status = {"phase":"ready","reason":"","version":candidate.version}
		return true

	func _process(_dt):
		if status.has("pack_retry") and status.pack_retry.attempt>retries.size():
			var data := download_status()
			assert(data.opening_zip and data.progress.percent==100 and data.progress.speed==0)
			assert(data.progress.done==body.size() and data.progress.complete==1)
			assert(meter.complete==0 and meter.done==0)
			retries.append(Notice.describe(data))

func _initialize():
	verify.call_deferred()

func verify():
	var cfg := {"origin":"","app_version":1}
	var updater := Offline.new()
	updater.store = Store.new()
	var folder := OS.get_cache_dir().path_join("pack-test-%s"%Time.get_ticks_usec())
	assert(DirAccess.make_dir_absolute(folder)==OK)
	updater.store.root = folder
	root.add_child(updater)
	var sample := folder.path_join("sample.zip")
	var writer := ZIPPacker.new()
	assert(writer.open(sample)==OK)
	assert(writer.start_file("sample")==OK)
	assert(writer.write_file(PackedByteArray([7]))==OK)
	assert(writer.close_file()==OK)
	assert(writer.close()==OK)
	var valid := FileAccess.get_file_as_bytes(sample)
	var bad := valid.slice(0,12)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bad)
	var broken := {"url":"world.zip","sha256":hash.finish().hex_encode(),"group":"required","size":bad.size()}
	var cached := {"url":"actors.zip","sha256":FileAccess.get_sha256(sample),"group":"required","size":valid.size()}
	assert(DirAccess.rename_absolute(sample,updater.store.path(cached))==OK)
	updater.doc.packs = {"world":broken,"actors":cached}
	updater.body = bad
	Engine.time_scale = 40
	await updater.start(cfg)
	assert(updater.requests==6 and not updater.activated and updater.status.reason=="pack_exhausted")
	assert(updater.retries.size()==5)
	for i in 5:
		var dialog:Dictionary = updater.retries[i]
		assert(dialog.title=="Lỗi giải nén" and dialog.ok==null and "world.zip" in dialog.content)
		assert("%d/5"%(i+1) in dialog.content)
	var notice := Notice.describe(updater.download_status())
	assert(notice.title=="Lỗi tải tài nguyên" and "lỗi giải nén" in notice.content and "6 lần" in notice.content)
	assert(notice.ok=={"op":"retry"} and updater.meter.complete==0)
	assert(DirAccess.get_files_at(folder).size()==1)
	updater.store.prior = updater.doc.duplicate(true)
	updater.store.prior.version = "v1"
	updater.store.prior.packs.world = cached.duplicate()
	updater.store.prior.packs.world.url = "world.zip"
	await updater.start(cfg)
	assert(updater.requests==12 and not updater.activated and updater.status.version=="v1")
	assert(updater.store.verified(updater.store.path(cached),cached))
	Engine.time_scale = 1
	assert(writer.open(sample)==OK)
	assert(writer.start_file("index")==OK)
	assert(writer.write_file(PackedByteArray([1,2,3]))==OK)
	assert(writer.close_file()==OK and writer.close()==OK)
	updater.body = FileAccess.get_file_as_bytes(sample)
	var fixed := {"url":"world.zip","sha256":FileAccess.get_sha256(sample),"group":"required","size":updater.body.size()}
	updater.doc.packs.world = fixed
	assert(DirAccess.remove_absolute(sample)==OK)
	updater.start(cfg)
	var saving := updater.download_status()
	assert(updater.cache.saving and not updater.activated and updater.busy)
	assert(saving.progress.complete==0 and saving.progress.percent==100 and saving.progress.done==fixed.size)
	assert(not saving.has("opening_zip"))
	var waiter := {}
	updater.ensure(fixed,waiter)
	assert(waiter.get("waiting_bytes")==fixed.size)
	await process_frame
	assert(updater.download_status().progress.percent==100)
	updater.cache.saved.emit()
	assert(not updater.meter.transfer.has("waiting_bytes"))
	var stage := updater.download_status()
	assert(stage.opening_zip and stage.progress.complete==1 and stage.progress.percent==100)
	var display := preload("res://src/ui/startup.gd").new()
	root.add_child(display)
	display.layout(Vector2(1280,720))
	display.display(stage)
	assert(display.lines[0].text=="Đang giải nén world.zip.")
	await process_frame
	assert(not waiter.has("waiting_bytes"))
	assert(updater.activated and updater.requests==13 and updater.status.phase=="ready")
	assert(display.finish_download(updater.download_status()))
	assert(display.lines[0].text=="Đang giải nén world.zip.")
	assert(display.lines[1].text=="Tải tài nguyên thành công!")
	assert(not display.finish_download(updater.download_status()))
	display.free()
	await updater.start(cfg)
	assert(updater.requests==13 and updater.meter.pending.is_empty())
	assert(DirAccess.remove_absolute(updater.store.path(fixed))==OK)
	assert(DirAccess.remove_absolute(updater.store.path(cached))==OK)
	assert(DirAccess.remove_absolute(folder)==OK)
	updater.free()
	print("PASS verified archive failure, bounded retries and intact fallback")
	quit()
