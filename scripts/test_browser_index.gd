extends SceneTree

const Region = preload("res://src/infra/content/region.gd")
const Catalog = preload("res://src/infra/content/catalog.gd")

func _initialize():
	var data = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	assert(data.size()==14)
	var digest := "a".repeat(64)
	for row in data:
		var size := int(row.size)
		var item := {"size":size,"sha256":digest,"url":"regions/"+digest+".zip"}
		var region := {"map":28,"side":128,"bounds":[1,1,1,1],"grid":item,"images":item}
		var packs := {}
		for id in ["world","actors"]:
			packs[id] = {"size":size,"sha256":digest,"url":id+".zip","group":"required"}
		var doc := {"schema":1,"version":"test","min_app":1,"max_app":1,"packs":packs}
		# Each ZIP is bounded at 64 MiB, whereas one reference bundle can be 128 MiB.
		var split := size>67108864 and size<=134217728
		assert(row.bundle==(size>0 and size<=134217728))
		assert(row.found==(row.bundle and row.indexed))
		assert(Region.valid(region,28 if row.indexed else 6)==(row.found and not split))
		assert(Catalog.valid(doc,1)==(row.bundle and not split))
		packs.world.url = "../world.zip"
		region.images.url = "regions/../file"
		assert(not Region.valid(region,28) and not Catalog.valid(doc,1))
	print("PASS browser index: 14 map and pack probes, including separate limits")
	quit()
