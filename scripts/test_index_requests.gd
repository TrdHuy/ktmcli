extends SceneTree

class Offline extends "res://src/infra/content/updater.gd":
	signal released
	var requests := []
	var reject := false

	func fetch(url:String,limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		requests.append([url,limit])
		await released
		return [] if reject else ['{"keys":{},"clips":{},"generation":42}'.to_utf8_buffer()]

func _initialize():
	verify.call_deferred()

func read_index(source:Offline,batch:Dictionary,results:Array):
	results.append(await source.layer_index(batch,"spells"))

func read_actor(source:Offline,results:Array):
	results.append(await source.unit_clip("7",0,"NormalStand"))

func verify():
	var source := Offline.new()
	root.add_child(source)
	source.settings = {"origin":"fixture/"}
	source.texture_profile = ""
	for mode in ["error","retire","success"]:
		source.retire_index()
		source.requests.clear()
		source.reject = mode=="error"
		var batch:Dictionary = source.actors
		var replies := []
		for _i in 4:
			read_index(source,batch,replies)
			read_actor(source,replies)
		assert(source.requests==[["fixture/regions/spells.json",2097152],["fixture/regions/units.json",1048576]])
		assert(not replies and batch.gate.pending==4)
		if mode=="retire":
			source.retire_index()
		source.released.emit()
		await process_frame
		assert(replies.size()==8 and batch.gate.pending==0)
		if mode=="success":
			assert(replies.filter(func(x):return x.get("generation")==42).size()==4)
			assert((await source.layer_index(batch,"spells")).generation==42 and source.requests.size()==2)
		else:
			assert(not batch.index and replies.all(func(x):return x.is_empty()))
		if mode=="error":
			source.reject = false
			read_index(source,batch,replies)
			assert(source.requests.size()==3)
			source.released.emit()
			assert(replies.back().generation==42)
	source.free()
	print("PASS coalesced scene indexes, retry and scene retirement")
	quit()
