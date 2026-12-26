extends SceneTree
const Cached = preload("res://src/infra/content/cached_resource.gd")
const InputGate = preload("res://src/game/ground_press.gd")

func _initialize():
	verify.call_deferred()

func interrupt(path:String,replies:Array):
	replies.append(await Cached.read(path,999999,self))

func verify():
	var folder := OS.get_cmdline_user_args()[0]
	assert(OS.get_user_data_dir().begins_with(folder+"/"))
	assert(DirAccess.make_dir_recursive_absolute("user://content")==OK)
	var key := "0123456789abcdef".repeat(16).hex_decode()
	var path := "user://content/sample.bin"
	var count := 0
	for line in FileAccess.get_file_as_string(folder.path_join("samples.txt")).split("\n",false):
		var sample:Dictionary = JSON.parse_string(line)
		var n := int(sample.n)
		assert(DirAccess.copy_absolute(folder.path_join("%d.bin"%n),path)==OK)
		assert((await Cached.read(path,n-1,self,key)).is_empty())
		await process_frame
		var start := Engine.get_process_frames()
		var response := await Cached.read(path,n,self,key)
		assert(Engine.get_process_frames()-start==int(sample.frames))
		assert(response.size()==1 and response[0].size()==n)
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(response[0])
		assert(digest.finish().hex_encode()==sample.sha)
		count += 1
	assert(count==6)
	var replies := []
	interrupt(path,replies)
	assert(replies.is_empty())
	var shorter := FileAccess.open(path,FileAccess.WRITE)
	shorter.store_string("cut")
	shorter.close()
	await process_frame
	assert(replies==[[]])
	assert((await Cached.read(path,3,self,key)).is_empty())
	assert((await Cached.read(path,3,self))==["cut".to_utf8_buffer()])
	for invalid in ["user://content/missing","user://content/../content/sample.bin","user://sample.bin"]:
		assert((await Cached.read(invalid,999999,self,key)).is_empty())
	var gate := InputGate.new()
	for i in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = i
		touch.position = Vector2(12,24)
		touch.pressed = true
		gate.observe(touch)
		assert(gate.schedule(touch,1)==(i==0))
	assert(gate.take(100)==Vector2.INF and gate.take(101)==Vector2(12,24))
	print("PASS runtime storage, six byte and frame matches, first touch and deferred callback")
	quit()
