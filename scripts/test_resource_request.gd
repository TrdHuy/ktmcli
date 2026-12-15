extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2 and OS.get_user_data_dir().begins_with(args[1]+"/"))
	var origin := args[0]
	var request := preload("res://infra/content/resource_request.gd").new()
	root.add_child(request)
	var progress := {"total":8}
	for code in [404,500,204,200]:
		var row:Array = await request.read(origin+str(code),1024,"",progress)
		assert(request.completed and request.failed==(code!=200))
		assert(request.response_code==code and progress.response_code==code)
		assert(not progress.has("request"))
		if code==200:
			assert(row.size()==1 and row[0].get_string_from_utf8()=="download")
		else:
			assert(row.is_empty())
	assert((await request.read(origin+"200",4,"",progress)).is_empty())
	assert(request.completed and request.failed and not progress.has("request"))
	assert(DirAccess.make_dir_recursive_absolute("user://content/")==OK)
	var path := "user://content/test.bin"
	var file := FileAccess.open(path,FileAccess.WRITE)
	var raw := PackedByteArray([0,128,255,0])
	file.store_buffer(raw)
	file.close()
	for wrong in ["user://content/missing","user://content/../content/test.bin","user://content2/test.bin"]:
		assert((await request.read(wrong,4,"",progress)).is_empty())
		assert(request.completed and request.failed and request.response_code==0)
	assert((await request.read(path,3,"",progress)).is_empty() and request.failed)
	assert((await request.read(path,4,"",progress))==[raw])
	assert(request.completed and not request.failed and progress.response_code==0 and not progress.has("request"))
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS persistent data, missing files, limits, traversal and HTTP state reset")
	assert(not progress.has("measure"))
	var measure := {}
	var chunked := await request.read(origin+"chunks",131072,"",{"measure":measure})
	assert(chunked.size()==1 and chunked[0].size()==131072)
	var sample:Dictionary = measure.requests[0]
	assert(sample.ms>=350 and sample.status==200 and sample.bytes==131072)
	assert(measure.network==sample.ms and measure.bytes==sample.bytes and sample.kind=="manifest")
	assert(sample.first>=0 and sample.body>0 and sample.first+sample.body==sample.ms)
	assert(not process_frame.is_connected(request.sample_body))
	print("PASS split response timing and observer cleanup")
	request.queue_free()
	var services := preload("res://infra/services.gd").new()
	root.add_child(services)
	var updater = services.content
	await updater.start({"origin":origin,"app_version":1})
	assert(updater.status.phase=="error" and updater.status.reason=="missing_pack")
	assert(not updater.busy and updater.meter.transfer.response_code==404)
	assert(DirAccess.get_files_at("user://content/").is_empty())
	var doc:Dictionary = JSON.parse_string((await updater.fetch(origin+"catalog.json",65536))[0].get_string_from_utf8())
	var pack:Dictionary = doc.packs.actors
	assert(await updater.required_pack(pack))
	assert(updater.meter.transfer.response_code==200)
	assert(FileAccess.get_sha256(updater.store.path(pack))==pack.sha256)
	assert(not FileAccess.file_exists(updater.store.path(pack)+".part"))
	assert(await updater.ensure(pack,progress))
	assert(not progress.has("response_code"))
	updater.active = doc
	services.maps = {"3":{"HorizontalCount":1,"VerticalCount":1,"Name":"region"}}
	services.connection.phase = "loading_region"
	services.connection.driver.map_id = 3
	await services.load_pending()
	assert(not updater.busy and services.loading.is_empty())
	assert(services.connection.phase=="resource_error")
	assert(not services.connection.driver.failure.is_empty())
	var dialog := preload("res://app/client_dialog.gd").session(services.connection.phase,services.connection.driver.failure)
	var flow := preload("res://app/flow.gd").new()
	flow.phase = services.connection.phase
	assert(flow.decide(dialog.ok)=="exit_game" and flow.decide({"op":"reconnect"})=="")
	var missing:Dictionary = await updater.load_region(4,services.maps["3"],progress)
	assert(missing.is_empty() and progress.response_code==404)
	assert(not progress.has("request") and not updater.busy)
	services.connection.phase = "loading_region"
	await services.connection.finish_region(false)
	assert(services.connection.phase=="lost")
	services.queue_free()
	await process_frame
	print("PASS transfer status, memory and file output, startup and map 404, 500 retry, cache reuse")
	quit()
