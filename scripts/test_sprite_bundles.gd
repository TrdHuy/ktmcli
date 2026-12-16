extends SceneTree

const Bundles = preload("res://infra/content/sprite_bundles.gd")

class LocalPack:
	func path(item:Dictionary) -> String:
		return item.path

func _initialize():
	verify.call_deferred()

func verify():
	var cache := Bundles.new(0)
	var texture := ImageTexture.create_from_image(Image.create_empty(4,4,false,Image.FORMAT_RGBA8))
	assert(not cache.acquire("bad",{}))
	cache.release("bad",0)
	assert(cache.references("bad")==0 and cache.lookup("bad","hud","Icon")==null)
	assert(cache.acquire("one",{"hud":{"Icon":texture}}))
	assert(cache.acquire("one",{}))
	assert(cache.references("one")==2)
	assert(cache.lookup("one","HUD","Icon")==texture)
	assert(cache.lookup("one","HUD","icon")==null)
	cache.release("one",100)
	cache.collect(10000)
	assert(cache.references("one")==1)
	cache.release("one",10001)
	cache.collect(20000)
	assert(cache.lookup("one","hud","Icon")==texture)
	assert(cache.acquire("one",{}))
	cache.collect(30000)
	assert(cache.references("one")==1)
	cache.release("one",30000)
	cache.collect(39999)
	assert(cache.lookup("one","hud","Icon")==texture)
	cache.collect(40000)
	assert(cache.lookup("one","hud","Icon")==null)
	assert(texture.get_size()==Vector2(4,4))
	var service := preload("res://infra/services.gd").new()
	root.add_child(service)
	var path := "user://roster-test-%d.zip"%OS.get_process_id()
	var pack := ZIPPacker.new()
	assert(pack.open(path)==OK)
	assert(pack.start_file("role_intro_logo.png")==OK)
	assert(pack.write_file(texture.get_image().save_png_to_buffer())==OK)
	assert(pack.close_file()==OK and pack.close()==OK)
	service.content.store = LocalPack.new()
	service.content.active = {"packs":{"intro":{"path":path}}}
	var first:Dictionary = service.roster_art(false)
	assert(first.skins.logo.get_size()==Vector2(4,4))
	assert(DirAccess.remove_absolute(path)==OK)
	assert(service.roster_art(false).skins.logo==first.skins.logo)
	assert(service.sprite_bundles.references(path)==1)
	service.release_roster()
	assert(service.sprite_bundles.references(path)==0)
	assert(service.roster_art(false).skins.logo==first.skins.logo)
	service.content.active.packs.intro.path = path+".new"
	assert(service.roster_art(false).is_empty())
	assert(service.sprite_bundles.references(path)==0)
	service.sprite_bundles.collect(Time.get_ticks_msec()+20000)
	assert(service.sprite_bundles.bundles.is_empty())
	service.free()
	print("PASS sprite bundle names, reference counts, reuse and timed collection")
	quit()
