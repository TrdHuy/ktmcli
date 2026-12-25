extends SceneTree

class Offline extends "res://src/infra/content/updater.gd":
	signal continue_read
	var document := {}
	var hold := false
	var reads := 0
	var transfers := 0

	func fetch(url:String,_limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		if url!="regions/atlas.json":
			transfers += 1
			return []
		reads += 1
		var snapshot := JSON.stringify(document).to_utf8_buffer()
		if hold:
			await continue_read
		return [snapshot]

class Store extends "res://src/infra/content/cache_store.gd":
	var folder := ""
	func path(item:Dictionary) -> String:
		return folder.path_join(item.sha256+".zip")

class Scene extends "res://app/main.gd":
	func _ready():
		set_process(false)
		waiting = true
		flow.phase = "playing"
		infra.content.free()
		infra.content = Offline.new()
		infra.content.store = Store.new()
		infra.content.settings = {"origin":""}
		add_child(infra)
		add_child(ui)
		add_child(post)
		post.world.add_child(game)
		game.tables = {"maps":{},"colonies":{},"cross":{"Maps":[]},
			"atlas":{"WorldMap":{"ImageFileName":"World","Places":[]},
				"Areas":[{"ID":1,"ImageFileName":"Valley","Places":[]}]}}
		ui.layout(Vector2(1280,720))

	func toggle():
		ui.local_map.change_tab()
		_process(0.0)

func _initialize():
	run.call_deferred()

func make_archive(store:Store,width:int) -> Dictionary:
	var path := store.folder.path_join("fixture.zip")
	var zip := ZIPPacker.new()
	assert(zip.open(path)==OK)
	for entry in ["World","Valley"]:
		assert(zip.start_file(entry+".png")==OK)
		var image := Image.create_empty(width,12,false,Image.FORMAT_RGBA8)
		assert(zip.write_file(image.save_png_to_buffer())==OK)
		assert(zip.close_file()==OK)
	assert(zip.close()==OK)
	var digest := FileAccess.get_sha256(path)
	var item := {"url":"regions/"+digest+".zip","sha256":digest,"size":FileAccess.get_file_as_bytes(path).size()}
	assert(DirAccess.rename_absolute(path,store.path(item))==OK)
	return item

func run():
	var scene := Scene.new()
	root.add_child(scene)
	var source:Offline = scene.infra.content
	var cache = scene.infra.sprite_bundles
	var local = scene.ui.local_map
	var world = local.world_map
	var point := {"id":1,"name":"One","hero":Vector2.ONE,"world":Vector2(600,600),"points":{}}
	var folder := OS.get_cache_dir().path_join("atlas-%d"%Time.get_ticks_usec())
	assert(DirAccess.make_dir_absolute(folder)==OK)
	source.store.folder = folder
	var first := make_archive(source.store,32)
	var second := make_archive(source.store,56)
	source.document = first
	local.present(point)
	scene.toggle()
	assert(world.visible and world.background.texture.get_width()==32)
	var texture:Texture2D = world.background.texture
	world.open_area(1)
	assert(world.background.texture!=texture)
	scene.toggle()
	assert(not world.visible and not world.images and not world.background.texture)
	scene.toggle()
	assert(world.background.texture==texture and source.reads==2)
	var first_key:String = scene.infra.world_key
	assert(cache.references(first_key)==1)
	scene.toggle()
	assert(cache.references(first_key)==0)

	# A delayed reply from a closed map cannot acquire or replace a newer atlas.
	source.hold = true
	scene.toggle()
	assert(local.toggle.disabled)
	local.dismiss()
	source.hold = false
	source.document = second
	local.present(point)
	scene.toggle()
	var next_key:String = scene.infra.world_key
	assert(next_key!=first_key and world.background.texture.get_width()==56)
	source.continue_read.emit()
	assert(cache.references(next_key)==1 and cache.references(first_key)==0)
	assert(world.background.texture.get_width()==56)
	cache.collect(Time.get_ticks_msec()+21000)
	assert(not cache.bundles.has(first_key) and cache.references(next_key)==1)
	local.dismiss()
	scene._process(0.0)
	assert(cache.references(next_key)==0 and source.transfers==0)

	# A live texture never bypasses verification when the installed file is gone.
	assert(DirAccess.remove_absolute(source.store.path(second))==OK)
	local.present(point)
	scene.toggle()
	assert(source.transfers==1 and not world.visible and not local.toggle.disabled)
	assert(not scene.infra.world_key and cache.references(next_key)==0)
	cache.collect(Time.get_ticks_msec()+42000)
	assert(cache.bundles.is_empty())
	assert(DirAccess.remove_absolute(source.store.path(first))==OK)
	assert(DirAccess.remove_absolute(folder)==OK)
	scene.free()
	print("PASS world sprites, stale replies, digest changes and collection")
	quit()
