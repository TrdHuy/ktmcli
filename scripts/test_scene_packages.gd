extends SceneTree

const Harness = preload("test_advertise_item.gd")
class Transfer extends "res://src/infra/content/updater.gd":
	signal ready_to_finish
	var blocked := false
	var results := []
	var calls := []
	func ensure_file(item:Dictionary,_progress:Dictionary={}) -> bool:
		calls.append(item.url)
		if blocked:
			await ready_to_finish
		return results.pop_front()

func _initialize():
	check.call_deferred()

func obtain(source:Transfer,name:String,replies:Array):
	var batch:Dictionary = source.actors
	batch.gate.begin()
	var ok := await source.scene_pack(batch,{"sha256":name,"url":name,"size":1})
	batch.gate.finish()
	replies.append([name,ok])

class Atlas extends "res://src/infra/content/asset_loader.gd":
	var reads := 0
	func component(_path:String) -> Dictionary:
		reads += 1
		return {"image":"fixture","frames":{}}

func obtain_layers(source:Transfer,output:Array):
	var skin := {"Armor":"01","Head":"02","Weapon":"","Rider":"","Mantle":""}
	output.append(await source.layers({"action":"Stand","sex":"Male","skin":skin,"direction":1}))

func check_parts(source:Transfer):
	source.blocked = false
	source.loader = Atlas.new()
	var digest := "e".repeat(64)
	var pack := {"sha256":digest,"size":12,"url":"regions/"+digest+".zip"}
	var index := {"layers":{"actions":{"":{"normal":{"Stand":"Stand"}}},"order":{"Male":{"DEFAULT":{}}}},
		"layers-Stand":{"Male/Armor/01":{"1":pack},"Male/Helm/02":{"1":pack}}}
	source.actors.index = index.duplicate(true)
	source.calls.clear()
	source.results = [false,true]
	var output := []
	for i in 4:
		obtain_layers(source,output)
	assert(source.actors.gate.pending==4 and not output and source.calls.size()==1)
	source.packages.answer(source.packages.prompt())
	await process_frame
	assert(output.size()==4 and source.calls.size()==2 and source.loader.reads==1)
	for value in output:
		assert(is_same(value.parts.Armor,value.parts.Head))
	assert(source.actors.gate.pending==0)
	source.retire_index()
	assert(not source.actors.has("components"))
	# Different parts of one pose load together, not one after another (#245).
	var second := {"sha256":"d".repeat(64),"size":12,"url":"regions/"+"d".repeat(64)+".zip"}
	source.actors.index = index.duplicate(true)
	source.actors.index["layers-Stand"]["Male/Helm/02"] = {"1":second}
	source.calls.clear()
	source.blocked = true
	source.results = [true,true]
	obtain_layers(source,output)
	assert(source.calls==[pack.url,second.url])
	source.blocked = false
	source.ready_to_finish.emit()
	source.results = [true,true]
	for i in 6:
		await process_frame
	assert(output.size()==5 and output.back().parts.keys()==["Armor","Head"])
	output.pop_back()
	source.loader.reads = 1
	source.retire_index()
	source.actors.index = index.duplicate(true)
	source.results = [true]
	obtain_layers(source,output)
	# Retire after download but before the deferred frame can decode it.
	source.retire_index()
	await process_frame
	assert(output.size()==5 and output.back().is_empty() and source.loader.reads==1)

func check():
	var scene := Harness.Scene.new()
	var source := Transfer.new()
	var library = scene.infra.services.library
	library.packs.free()
	library.packs = source
	library.add_child(source)
	root.add_child(scene)
	var replies := []
	source.results = [false]
	obtain(source,"native",replies)
	assert(replies==[["native",false]] and not source.packages.waiting)
	replies.clear()
	source.animations.deferred = true
	source.results = [false,false,false,true,true]
	for i in 4:
		obtain(source,"shirt",replies)
	obtain(source,"boots",replies)
	assert(source.calls==["native","shirt","boots"] and not replies)
	var dialog = scene.view.client_dialog
	scene.view.cover.show()
	scene.enter_phase("playing")
	assert(dialog.visible and dialog.current.title=="Không thể tải tài nguyên" and dialog.current.cancel==null,str([dialog.visible,dialog.current,scene.infra.content().failed_pack()]))
	var initial:Dictionary = dialog.current.ok
	scene.act({"op":"retry_scene_pack","serial":0})
	assert(source.calls.size()==3)
	dialog.reply(true)
	var events:Array = scene.view.drain()
	assert(events.has(initial))
	scene.act(initial)
	assert(source.calls.size()==4 and not replies)
	scene.enter_phase("playing")
	assert(dialog.current.ok.serial!=initial.serial)
	scene.act(initial)
	assert(source.calls.size()==4)
	scene.act(dialog.current.ok)
	scene.enter_phase("playing")
	assert(replies==[["boots",true]] and dialog.visible)
	scene.act(dialog.current.ok)
	scene.enter_phase("playing")
	assert(not dialog.visible and replies.count(["shirt",true])==4)
	assert(source.packages.active.is_empty() and source.actors.gate.pending==0)

	# Cancel after a failed transfer, then deliver a stale confirmation into
	# a fresh scene requesting the exact same file.
	var prior:Dictionary = source.actors
	source.results = [false,false]
	for i in 3:
		obtain(source,"shirt",replies)
	scene.enter_phase("playing")
	var stale:Dictionary = dialog.current.ok
	source.retire_index()
	scene.enter_phase("loading_region")
	assert(not dialog.visible and prior.gate.pending==0 and replies.count(["shirt",false])==3)
	obtain(source,"shirt",replies)
	var fresh := source.packages.prompt()
	scene.act(stale)
	assert(fresh>0 and source.packages.prompt()==fresh)
	source.retire_index()

	# Waiting consumers leave immediately. Late success must not populate
	# the new scene or trigger an orphaned retry prompt.
	source.blocked = true
	source.results = [true]
	replies.clear()
	prior = source.actors
	for i in 4:
		obtain(source,"late",replies)
	source.retire_index()
	assert(replies.size()==3 and prior.gate.pending==1)
	source.ready_to_finish.emit()
	assert(replies.count(["late",false])==4 and prior.gate.pending==0)
	assert(not source.packages.prompt() and not source.packages.active)

	# Re-request the same digest from a new scene while the old request
	# finishes. Its error must not publish a retry in the new scene.
	source.results = [false,true]
	replies.clear()
	obtain(source,"same",replies)
	source.retire_index()
	obtain(source,"same",replies)
	source.ready_to_finish.emit()
	await process_frame
	assert(not source.packages.prompt() and replies==[["same",false]])
	source.ready_to_finish.emit()
	assert(replies==[["same",false],["same",true]])
	# No index entry for the optional standing pose: do not request a ZIP.
	source.actors.index.normalstand1 = {"keys":{},"clips":{}}
	source.texture_profile = ""
	var before := source.calls.size()
	assert((await source.unit_clip("passerby129",0,"NormalStand")).is_empty())
	assert(not source.packages.prompt() and source.calls.size()==before)
	await check_parts(source)
	scene.free()
	print("PASS shared scene pack, explicit retry, stale confirmation, cancellation and optional stand")
	quit()
