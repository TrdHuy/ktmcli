extends SceneTree

class Source extends "res://src/infra/content/updater.gd":
	signal ready_pack
	signal ready_voices
	var packs := 0
	var fetched := 0
	var rejected := true
	var valid_voice := true

	func ensure_file(_item:Dictionary,progress:Dictionary={}) -> bool:
		packs += 1
		await ready_pack
		progress.response_code = 404 if rejected else 200
		return not rejected

	func fetch(url:String,limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		assert(url=="fixture/regions/voices.json" and limit==524288)
		fetched += 1
		await ready_voices
		return [('{"actors":{},"clips":{}}' if valid_voice else '{"actors":[]}').to_utf8_buffer()]

func _initialize():
	verify.call_deferred()

func get_pack(source:Source,results:Array,size:=3,digest:="abc"):
	var progress := {}
	var ok := await source.ensure({"sha256":digest,"size":size,"url":"one.zip"},progress)
	results.append([ok,progress.get("response_code",-1)])

func get_voice(source:Source,results:Array):
	results.append(await source.unit_audio(source.actors,"7","NormalStand"))

func verify():
	var source := Source.new()
	root.add_child(source)
	source.settings = {"origin":"fixture/"}
	for rejected in [true,false]:
		var results := []
		source.rejected = rejected
		for i in 5:
			get_pack(source,results,3,"abc" if i%2 else "AbC")
		assert(source.packs==(1 if rejected else 2) and not results)
		source.ready_pack.emit()
		await process_frame
		assert(results.size()==5 and source.fetching.is_empty())
		for row in results:
			assert(row==[not rejected,404 if rejected else 200])
	var mismatched := []
	get_pack(source,mismatched)
	get_pack(source,mismatched,4)
	source.ready_pack.emit()
	await process_frame
	assert(mismatched.size()==1 and source.packs==4)
	source.ready_pack.emit()
	await process_frame
	assert(mismatched.size()==2)
	for mode in ["invalid","retired","success"]:
		source.valid_voice = mode!="invalid"
		var results := []
		for i in 5:
			get_voice(source,results)
		assert(source.fetched==["invalid","retired","success"].find(mode)+1 and not results)
		if mode=="retired":
			source.retire_index()
		source.ready_voices.emit()
		await process_frame
		assert(results.size()==5 and source.voice_index.is_empty()==(mode!="success"))
	source.free()
	print("PASS shared resource failures, independent retry and retired voice index")
	quit()
