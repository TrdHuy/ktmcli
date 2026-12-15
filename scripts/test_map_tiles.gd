extends SceneTree

const Loader = preload("res://infra/content/asset_loader.gd")
const Layers = preload("res://game/world/map_layers.gd")

func _initialize():
	run.call_deferred()

func run():
	var loader := Loader.new()
	var cache = loader.map_tiles
	var grid := Layers.new()
	grid.configure({"HorizontalCount":14,"VerticalCount":10})
	grid.follow(Vector2(6,4)*2048,0.0)
	assert(grid.slots.size()==60 and grid.slots.front()==16 and grid.slots[1]==30 and grid.slots.back()==95)
	cache.focus(grid.slots)
	var path := OS.get_cache_dir().path_join("map-parts-%d.zip"%OS.get_process_id())
	var writer := ZIPPacker.new()
	assert(writer.open(path)==OK)
	var bytes := Image.create(2048,2048,false,Image.FORMAT_RGB8).save_webp_to_buffer(true)
	assert(cache.valid(bytes))
	assert(not cache.valid(bytes.slice(0,bytes.size()-1)))
	for offset in [0,4,8,12,16,20,23,26,28]:
		var broken := bytes.duplicate()
		broken[offset] ^= 1
		assert(not cache.valid(broken))
	for i in range(1,141):
		writer.start_file("t%d.webp"%i)
		if i!=140:
			writer.write_file(bytes)
		writer.close_file()
	writer.close()
	assert(loader.switch_images(path,140))
	assert(cache.pending.is_empty())
	cache.focus(grid.slots)
	while cache.pending:
		var id:int = cache.pending.pop_front()
		assert(await loader.prepare_tile(id,id==16))
	assert(cache.packed.size()==60 and loader.visible.keys()==[16])
	# Move one column. Only six new reads are needed. A tile the camera
	# reaches before background loading completes is available immediately.
	grid.follow(Vector2(7,4)*2048,0.5)
	cache.focus(grid.slots)
	assert(cache.pending.size()==6 and cache.packed.size()==54 and not cache.packed.has(16))
	assert(loader.tiles([95,96]).size()==2 and cache.packed.has(96))
	while cache.pending:
		cache.prefetch(loader.terrain)
	assert(cache.packed.size()==60 and cache.failed==0)
	assert(not await loader.prepare_tile(140,false) and cache.failed==140)
	loader.clear_tiles()
	assert(cache.failed==0 and not cache.packed and not loader.visible)
	loader.terrain.close()
	DirAccess.remove_absolute(path)
	var args := OS.get_cmdline_user_args()
	if args:
		assert(await measure(args[0])==3)
	print("PASS 60-slot map windows, overlapping cache, visible misses and invalid tiles")
	quit()

func measure(base:String) -> int:
	var world := ZIPReader.new()
	assert(world.open(base.path_join("http/v2/world.zip"))==OK)
	var maps:Dictionary = JSON.parse_string(world.read_file("tables.json").get_string_from_utf8()).maps
	world.close()
	var loader := Loader.new()
	var spawns := {6:Vector2(3030,4630),28:Vector2(9110,1110),55:Vector2(3000,2290)}
	var count := 0
	for map in spawns:
		var definition:Dictionary = maps[str(map)]
		var doc:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("regions/%d.json"%map)))
		var path := base.path_join(doc.images.url)
		assert(FileAccess.get_sha256(path)==doc.images.sha256)
		assert(loader.switch_images(path,int(definition.HorizontalCount*definition.VerticalCount)))
		var plan := Layers.entrance(definition,spawns[map],Vector2(1280,720),300.0)
		var cache = loader.map_tiles
		var begin := Time.get_ticks_msec()
		cache.focus(plan.slots)
		var total := 0
		while cache.pending:
			var id:int = cache.pending.pop_front()
			assert(await loader.prepare_tile(id,plan.visible.has(id)))
			total += cache.packed[id].size()
		assert(cache.packed.size()+plan.slots.count(-1)==60 and not cache.failed)
		assert(loader.visible.size()==plan.visible.size())
		print("MAP ",map," packed=",cache.packed.size()," bytes=",total," textures=",loader.visible.size()," ms=",Time.get_ticks_msec()-begin)
		count += 1
	return count
