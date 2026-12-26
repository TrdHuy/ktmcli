extends SceneTree

class ObservedRequest:
	extends "res://src/infra/content/resource_request.gd"
	var events := []

	func _failure():
		assert(not failed and not completed)
		super._failure()
		events.append("failure")

	func _complete(progress:Dictionary):
		assert(not completed)
		super._complete(progress)
		assert(completed and progress.response_code==response_code)
		events.append("complete")

# A one-second budget stands in for the 12 s catalog limit.
class ShortBudget:
	extends "res://src/infra/content/resource_request.gd"
	func start_budget(_seconds:float):
		super.start_budget(1.0)
	# As in the web export.
	func threaded() -> bool:
		return false

# A slow phone spends 45 s in the first frame. HTTPRequest.timeout runs on
# frame time and used to fail the catalog before the request left. The
# budget counts at most 250 ms of a long frame, but still ends a silent server.
func check_stall(origin:String):
	var request := ShortBudget.new()
	root.add_child(request)
	var answer := [null]
	var reading := func(): answer[0] = await request.read(origin+"200",1024)
	reading.call()
	OS.delay_msec(2500)
	while answer[0]==null:
		await process_frame
	assert(answer[0].size()==1 and answer[0][0].get_string_from_utf8()=="download" and not request.failed)
	var started := Time.get_ticks_msec()
	assert((await request.read(origin+"slow",1024)).is_empty() and request.failed and request.response_code==0)
	var waited := Time.get_ticks_msec()-started
	assert(waited>=900 and waited<2500,str(waited))
	assert(not process_frame.is_connected(request.spend_budget))
	request.queue_free()
	print("PASS a 2.5 s frame keeps the request alive, a silent server still times out after ",waited," ms")

func check_http(origin:String,path:String):
	var request := ObservedRequest.new()
	root.add_child(request)
	# Sent status, observed status and success are independent on disconnect.
	for row in [["success",200,200,true],["missing",404,404,false],["truncated",200,0,false]]:
		request.events.clear()
		var state := {}
		var start := Time.get_ticks_msec()
		var result := await request.read(origin+row[0],128,path,state)
		assert(Time.get_ticks_msec()-start<15000)
		var success:bool = row[3]
		assert(request.completed and request.response_code==row[2])
		assert(request.failed!=success and result.is_empty()!=success)
		assert(request.events==(["complete"] if success else ["failure","complete"]))
		# HTTPRequest removes a partial output on disconnect and reports 0.
		# Never recover a guessed code or leave a stage marked installable.
		assert(FileAccess.file_exists(path)==(row[2]!=0))
		print("HTTP ",row[0]," sent=",row[1]," observed=",request.response_code," events=",request.events)
		if success:
			assert(FileAccess.get_file_as_bytes(path)=="fixture-body".to_utf8_buffer())
		if FileAccess.file_exists(path):
			assert(DirAccess.remove_absolute(path)==OK)
	request.queue_free()
	print("PASS HTTP completion order and staged outputs on 200, 404 and truncated 200")

func _initialize():
	call_deferred("verify")

func check_progress():
	var sample = preload("res://src/infra/content/resource_request.gd").Progress.new()
	for row in [[0,0,128,0],[99,64,128,0],[100,64,128,64],[199,96,128,64],
			[201,96,128,96],[300,124,128,96],[301,130,128,128],[401,130,-1,0],[501,130,0,0]]:
		sample.report(row[0],row[1],row[2])
		assert(sample.get_downloaded_bytes()==row[3])
	print("PASS transfer sampling, frame drift, missing length and overflow")

func check_cached_catalog(store,doc:Dictionary):
	const INDEX := preload("res://src/infra/content/cache_store.gd").INDEX
	assert(not FileAccess.file_exists(INDEX))
	var marker := PackedByteArray([239,187,191])
	var body := JSON.stringify(doc).to_utf8_buffer()
	for input in [marker+marker+body,body+PackedByteArray([0]),"{".to_utf8_buffer()]:
		var file := FileAccess.open(INDEX,FileAccess.WRITE)
		assert(file and file.store_buffer(input))
		file.close()
		var previous = store.previous()
		if input[0]==239:
			assert(previous==doc)
		else:
			assert(previous==null)
	assert(DirAccess.remove_absolute(INDEX)==OK)
	print("PASS local manifest leading marks and damaged file recovery")

func check_cached_pack(updater,pack:Dictionary):
	var original:String = updater.store.path(pack)
	var upper := pack.merged({"sha256":pack.sha256.to_upper()},true)
	var mixed := pack.merged({"sha256":upper.sha256.left(18)+pack.sha256.substr(18)},true)
	for metadata in [upper,mixed]:
		var progress := {}
		assert(updater.store.path(metadata)==original)
		assert(await updater.ensure(metadata,progress) and not progress.has("response_code"))
	# Upgrade from an older build that used the literal catalog spelling.
	var legacy := "user://content/%s.zip"%mixed.sha256
	assert(original!=legacy and DirAccess.rename_absolute(original,legacy)==OK)
	var fresh := preload("res://src/infra/content/cache_store.gd").new()
	for metadata in [pack,upper,mixed]:
		assert(fresh.path(metadata)==legacy and fresh.verified(legacy,metadata))
	assert(not fresh.verified(legacy,pack.merged({"size":int(pack.size)+1},true)))
	assert(DirAccess.rename_absolute(legacy,original)==OK)
	print("PASS digest case, cache reuse and legacy pack lookup")

func check_buffered_writer(path:String):
	var old := FileAccess.open(path,FileAccess.WRITE)
	assert(old.store_string("old data"))
	old.close()
	var writer := preload("res://src/infra/content/download_writer.gd").new(path)
	var stage := FileAccess.open(path,FileAccess.READ)
	assert(stage and stage.get_length()==0)
	stage.close()
	assert(not writer.append(null,0) and not writer.append(PackedByteArray(),0))
	assert(not writer.append(PackedByteArray([9]),2))
	assert(writer.progress()==0.0 and writer.received==0)
	writer.declared = 10
	assert(writer.append(PackedByteArray([1,2,99]),2))
	assert(is_equal_approx(writer.progress(),0.2))
	assert(writer.append(PackedByteArray([3,99]),1))
	assert(writer.finish() and not writer.append(PackedByteArray([4]),1))
	assert(FileAccess.get_file_as_bytes(path)==PackedByteArray([1,2,3]))
	writer = preload("res://src/infra/content/download_writer.gd").new(path)
	writer.declared = 100
	assert(writer.append(PackedByteArray([1,2]),2) and writer.finish())
	assert(is_equal_approx(writer.progress(),0.02))
	assert(FileAccess.get_file_as_bytes(path)==PackedByteArray([1,2]))
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS buffered writer truncation, byte counts, null and empty input, declared progress, independent verification")

func check_writer(request,origin:String,path:String):
	var old := FileAccess.open(path,FileAccess.WRITE)
	assert(old.store_string("old".repeat(32768)))
	old.close()
	var progress := {"total":65539}
	var observed := []
	var observe := func():
		if not progress.has("request") or progress.request.get_downloaded_bytes()!=65536 or observed:
			return
		# Inspect only the disposable stage while the server holds back the tail.
		var stage := FileAccess.open(path,FileAccess.READ)
		assert(stage and stage.get_length()<=65536 and not request.completed)
		stage.close()
		observed.append(65536)
	process_frame.connect(observe)
	var value:Array = await request.read(origin+"fragments",65539,path,progress)
	process_frame.disconnect(observe)
	assert(observed==[65536] and request.completed and not request.failed and value.size()==1)
	var expected := "z".repeat(65536).to_utf8_buffer()
	expected.append_array(PackedByteArray([0,255,3]))
	assert(FileAccess.get_file_as_bytes(path)==expected and not progress.has("request"))
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS truncated old stage before completion and exact three-byte binary tail")

func verify():
	check_progress()
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2 and OS.get_user_data_dir().begins_with(args[1]+"/"))
	var origin := args[0]
	await check_stall(origin)
	var request := preload("res://src/infra/content/resource_request.gd").new()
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
	await check_http(origin,path)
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
	var expected := PackedByteArray([0,1,255,195,169,10])
	assert(await request.read(origin+"binary",128)==[expected])
	assert((await request.read(origin+"short",128)).is_empty())
	# HTTPRequest reports a dropped transfer without exposing its original 200.
	assert(request.completed and request.failed and request.response_code==0)
	for key in ["404","short","binary"]:
		var previous := FileAccess.open(path,FileAccess.WRITE)
		previous.store_string("a much longer stale download")
		previous.close()
		var value := await request.read(origin+key,128,path,progress)
		assert(request.completed and request.failed==(key!="binary"))
		assert(request.response_code=={"404":404,"short":0,"binary":200}[key])
		assert(value.is_empty()==request.failed)
		assert(FileAccess.file_exists(path)==(key!="short"))
		if key=="binary":
			assert(FileAccess.get_file_as_bytes(path)==expected)
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS exact binary, truncated body and failed staged file")
	print("PASS persistent data, missing files, limits, traversal and HTTP state reset")
	assert(not progress.has("measure"))
	var measure := {}
	var observed := []
	var trace := {"measure":measure,"total":131072}
	var observe := func():
		if trace.has("request"):
			var count:int = trace.request.get_downloaded_bytes()
			if not observed or count!=observed.back():
				observed.append(count)
	process_frame.connect(observe)
	var chunked := await request.read(origin+"chunks",131072,"",trace)
	process_frame.disconnect(observe)
	assert(not trace.has("request") and not request.display)
	assert(observed and observed.front()==0 and 65536 in observed)
	assert(chunked.size()==1 and chunked[0].size()==131072)
	var sample:Dictionary = measure.requests[0]
	assert(sample.ms>=350 and sample.status==200 and sample.bytes==131072)
	assert(measure.network==sample.ms and measure.bytes==sample.bytes and sample.kind=="manifest")
	assert(sample.first>=0 and sample.body>0 and sample.first+sample.body==sample.ms)
	assert(not process_frame.is_connected(request.sample_body))
	print("PASS split response timing and observer cleanup")
	check_buffered_writer(path)
	await check_writer(request,origin,path)
	request.queue_free()
	var services := preload("res://src/infra/services.gd").new()
	root.add_child(services)
	var updater = services.library.packs
	updater.settings = {"origin":origin}
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(expected)
	var interrupted := {"url":"short","size":100,"sha256":digest.finish().hex_encode()}
	var original:String = updater.store.path(interrupted)
	var old := FileAccess.open(original,FileAccess.WRITE)
	old.store_buffer(raw)
	old.close()
	assert(not await updater.ensure(interrupted))
	assert(FileAccess.get_file_as_bytes(original)==raw and not FileAccess.file_exists(original+".part"))
	# A successful HTTP body still has to match the installer size and hash.
	for invalid in [{"url":"binary","sha256":interrupted.sha256,"size":100},
			{"url":"binary","sha256":"0".repeat(64),"size":expected.size()}]:
		var target:String = updater.store.path(invalid)
		assert(not await updater.ensure(invalid,progress) and progress.response_code==200)
		assert(not FileAccess.file_exists(target+".part"))
		assert(FileAccess.get_file_as_bytes(original)==raw)
		if target!=original:
			assert(not FileAccess.file_exists(target))
	assert(DirAccess.remove_absolute(original)==OK)
	await updater.start({"origin":origin,"app_version":1})
	assert(updater.status.phase=="error" and updater.status.reason=="missing_pack")
	assert(not updater.busy and updater.meter.transfer.response_code==404)
	assert(DirAccess.get_files_at("user://content/").is_empty())
	var doc:Dictionary = JSON.parse_string((await updater.fetch(origin+"catalog.json",65536))[0].get_string_from_utf8())
	check_cached_catalog(updater.store,doc)
	var pack:Dictionary = doc.packs.actors
	assert(await updater.required_pack(pack))
	assert(updater.meter.transfer.response_code==200)
	assert(FileAccess.get_sha256(updater.store.path(pack))==pack.sha256)
	assert(not FileAccess.file_exists(updater.store.path(pack)+".part"))
	assert(await updater.ensure(pack,progress))
	assert(not progress.has("response_code"))
	await check_cached_pack(updater,pack)
	updater.active = doc
	services.maps = {"3":{"HorizontalCount":1,"VerticalCount":1,"Name":"region"}}
	services.gateway.link.phase = "loading_region"
	services.gateway.link.driver.map_id = 3
	await services.load_pending()
	assert(not updater.busy and services.loading.is_empty())
	assert(services.gateway.link.phase=="resource_error")
	assert(not services.gateway.link.driver.failure.is_empty())
	var dialog := preload("res://src/flow/client_dialog.gd").session(services.gateway.link.phase,services.gateway.link.driver.failure)
	var flow := preload("res://src/flow/session_rules.gd").new()
	flow.phase = services.gateway.link.phase
	assert(flow.decide(dialog.ok)=="exit_game" and flow.decide({"op":"reconnect"})=="")
	var missing:Dictionary = await updater.load_region(4,services.maps["3"],progress)
	assert(missing.is_empty() and progress.response_code==404)
	assert(not progress.has("request") and not updater.busy)
	services.gateway.link.phase = "loading_region"
	await services.gateway.link.finish_region(false)
	assert(services.gateway.link.phase=="lost")
	services.queue_free()
	await process_frame
	print("PASS transfer status, memory and file output, startup and map 404, 500 retry, cache reuse")
	quit()
