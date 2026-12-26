extends SceneTree

func _initialize():
	verify.call_deferred()

func image(w:int,h:int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(w,h,false,Image.FORMAT_RGBA8))

func verify():
	var manager := preload("res://src/infra/content/sprite_bundles.gd").new(0)
	var original := image(1021,698)
	assert(manager.acquire("pack",{"region":{"World":original,"Valley":image(840,660),
		"CrossServerMap":image(1021,808),"colony-Background":image(1509,1017)}}))
	var atlas := manager.atlas("pack","Region")
	var slot := preload("res://src/ui/atlas_image.gd").new(false,2.0)
	slot.enable(atlas,"World")
	assert(slot.texture==original and slot.extent(Vector2.ONE)==Vector2.ONE)
	slot.pixel_perfect = true
	slot.select(atlas,"")
	assert(slot.texture==original and slot.extent(Vector2.ZERO)==Vector2(2042,1396))
	slot.select(atlas,"world")
	assert(not slot.texture and slot.extent(Vector2.ONE)==Vector2.ONE)
	slot.enable(atlas,"Valley")
	assert(not slot.pixel_perfect and slot.texture==atlas.Valley)
	slot.disable()
	assert(not slot.texture)
	var panel := preload("res://src/ui/world_map.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	var catalog := {"maps":{},"colonies":{},"current":0,"cross":{"Maps":[]},
		"atlas":{"WorldMap":{"ImageFileName":"World","Places":[]},
		"Areas":[{"ID":1,"ImageFileName":"Valley","Places":[]}]}}
	panel.display(catalog,atlas)
	assert(panel.canvas_size.is_equal_approx(Vector2(1123.1,767.8)))
	assert(panel.background.texture==original)
	panel.open_area(1)
	assert(panel.canvas_size.is_equal_approx(Vector2(924,726)))
	assert(panel.project(Vector2(462,363)).is_equal_approx(panel.size/2))
	panel.open_cross()
	assert(panel.canvas_size.is_equal_approx(Vector2(1123.1,888.8)))
	panel.query()
	assert(panel.canvas_size.is_equal_approx(Vector2(1659.9,1118.7)))
	panel.open_area(99)
	assert(not panel.background.texture)
	panel.open_area(-1)
	manager.release("pack",0)
	manager.collect(10000)
	assert(not manager.bundles and panel.background.texture==original)
	panel.dismiss()
	assert(not panel.background.texture and not panel.images)
	panel.free()
	print("PASS atlas snapshot, native sizing, page switch, release and expiry")
	quit()
