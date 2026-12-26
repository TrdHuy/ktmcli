extends Node

const BUFFERS = preload("res://src/infra/content/browser_buffers.gd")
const Sync = preload("res://src/infra/content/browser_storage.gd")
const Probe = preload("res://src/infra/browser_observation.gd")
const PATH := "user://content/reload.bin"

var completed := []

func store(index:int):
	var saved := await Sync.flush(get_tree())
	completed.append([index,saved])

var downloads := []

func download(updater,pack:Dictionary):
	downloads.append(await updater.ensure(pack,{}))

var scene_replies := []

func request_failed_scene(updater,pack:Dictionary):
	scene_replies.append(await updater.scene_pack(updater.actors,pack))

func check_pack(warm:bool):
	var updater := preload("res://src/infra/content/updater.gd").new()
	add_child(updater)
	var origin:String = Engine.get_singleton("JavaScriptBridge").get_interface("location").origin+"/"
	updater.settings = {"origin":origin}
	var descriptor := await updater.fetch(origin+"fixture.json",2048)
	assert(not descriptor.is_empty())
	var pack:Dictionary = JSON.parse_string(descriptor[0].get_string_from_utf8())
	var path:String = updater.store.path(pack)
	var expired := {"pack_deadline":Time.get_ticks_msec()-1}
	assert((await updater.fetch(origin+"expired.zip",32,path+".part",expired)).is_empty())
	assert(not FileAccess.file_exists(path+".part"))
	assert(updater.store.verified(path,pack)==warm)
	download(updater,pack)
	download(updater,pack)
	while downloads.size()<2:
		await get_tree().process_frame
	assert(downloads==[true,true] and updater.fetching.is_empty())
	var map := preload("res://src/infra/content/region.gd").unpack({"side":128,"map":6,"bounds":[1,1,1,1]},path)
	assert(map.id==6 and map.mask.size()==16384 and map.zones.size()==16384)
	assert(not FileAccess.file_exists(path+".part"))
	if warm:
		assert(updater.store.previous().grid.sha256==pack.sha256)
	else:
		assert(updater.store.activate({"grid":pack}))
	# An unverified replacement must never become active or evict the good ZIP.
	for expected in [pack.size,pack.size-1,pack.size+1]:
		var broken := {"url":"broken.zip","size":expected,"sha256":"b".repeat(64)}
		assert(not await updater.ensure(broken,{}))
		var candidate:String = updater.store.path(broken)
		assert(not FileAccess.file_exists(candidate) and not FileAccess.file_exists(candidate+".part"))
		assert(updater.store.previous().grid.sha256==pack.sha256)
		assert(updater.store.verified(path,pack))
	# A declared, damaged scene pack needs explicit confirmation. Four
	# consumers share one transfer and leave together on scene retirement.
	var broken_pack := {"url":"broken.zip","size":pack.size,"sha256":"c".repeat(64)}
	for i in 4:
		request_failed_scene(updater,broken_pack)
	while not updater.packages.prompt():
		await get_tree().process_frame
	var token:int = updater.packages.prompt()
	updater.packages.answer(token)
	while not updater.packages.prompt():
		await get_tree().process_frame
	assert(updater.packages.prompt()!=token and not scene_replies)
	updater.retire_index()
	assert(scene_replies.count(false)==4 and not updater.packages.prompt())
	updater.queue_free()

func check_scene(observer:RefCounted):
	var updater := preload("res://src/infra/content/updater.gd").new()
	add_child(updater)
	var origin:String = Engine.get_singleton("JavaScriptBridge").get_interface("location").origin+"/"
	updater.settings = {"origin":origin}
	updater.animations.deferred = true
	var pack:Dictionary = JSON.parse_string((await updater.fetch(origin+"fixture.json",2048))[0].get_string_from_utf8())
	assert(await updater.scene_pack(updater.actors,pack))
	assert(updater.store.verified(updater.store.path(pack),pack))
	observer.publish("scene",[],true,Vector2.ZERO,"playing",{},BUFFERS.snapshot())

func _ready():
	preload("res://audio_buffers.gd").check()
	var observer := Probe.new()
	assert(Probe.available())
	observer.publish("boot",["login"],false,Vector2.ZERO,"guest",{},BUFFERS.snapshot())
	var window = Engine.get_singleton("JavaScriptBridge").get_interface("window")
	if window.location.search in ["?race","?scene"]:
		while not window.beginPack:
			await get_tree().process_frame
	if window.location.search=="?scene":
		await check_scene(observer)
		return
	var warm := FileAccess.file_exists(PATH)
	if warm:
		assert(FileAccess.get_file_as_string(PATH)=="persistent-qa")
	else:
		assert(DirAccess.make_dir_recursive_absolute("user://content")==OK)
		var file := FileAccess.open(PATH,FileAccess.WRITE)
		file.store_string("persistent-qa")
		file.close()
	# Web virtual files must be read locally, including across frame boundaries.
	var content := PackedByteArray()
	content.resize(256*1024+1)
	content.fill(47)
	var cached := FileAccess.open(PATH+".slice",FileAccess.WRITE)
	cached.store_buffer(content)
	cached.close()
	var reader := preload("res://src/infra/content/resource_request.gd").new()
	add_child(reader)
	await get_tree().process_frame
	var frame := Engine.get_process_frames()
	assert((await reader.read(PATH+".slice",content.size()))==[content])
	assert(Engine.get_process_frames()-frame==1)
	assert((await reader.read(PATH+".missing",8)).is_empty())
	assert(reader.response_code==0 and reader.failed)
	reader.queue_free()
	await check_pack(warm)
	for i in 3:
		store(i)
	while completed.size()<3:
		await get_tree().process_frame
	var saved:bool = completed[0][1]
	for i in 3:
		assert(completed.has([i,saved]))
	var stage := "warm" if warm else "cold"
	var role := {1:14,2:"Thử",12:6,7:42,41:21,9:4455667788,27:[{2:11,9:4,3:-1}],43:"hidden"}
	observer.publish(stage if saved else "failed",["role-select","dialog"],true,Vector2(7800,3400),"playing",role,BUFFERS.snapshot())
