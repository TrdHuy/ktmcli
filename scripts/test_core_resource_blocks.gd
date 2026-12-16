extends SceneTree
const Cached = preload("res://infra/content/cached_resource.gd")
const Legacy = preload("res://infra/content/legacy_bundle.gd")

var ticks := 0

func _initialize():
	process_frame.connect(func(): ticks += 1)
	verify.call_deferred()

func verify():
	var mode = str(ProjectSettings.get_setting("ktmcore/resource_blocks","script"))
	var folder := "user://content/"
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder+"smoke-%s-%s.tmp"%[OS.get_process_id(),Time.get_ticks_usec()]
	var key := PackedByteArray()
	key.resize(128)
	for i in key.size():
		key[i] = i
	# 174763 payload bytes consume exactly 262144 operations.
	for count in [0,1,174762,174763,174764,400000]:
		var source := PackedByteArray()
		source.resize(count+136)
		source.fill(21)
		var codec := Legacy.new()
		assert(codec.open(source.duplicate(),key))
		codec.encode()
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_buffer(codec.block)
		file.close()
		var limit := source.size()
		var start := ticks
		var decoded := await Cached.read(path,limit,self,key)
		var frames := ticks-start
		assert(decoded==[source])
		assert(frames=={0:0,1:0,174762:0,174763:1,174764:1,400000:3}[count])
	assert((await Cached.read(path,500000,self,PackedByteArray([1]))).is_empty())
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS resource_blocks ",mode)
	quit()
