extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2)
	assert(OS.get_user_data_dir().begins_with(args[1].get_base_dir()+"/"))
	var manifest:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var archive = load("res://src/infra/content/archive.gd")
	var base := args[1].get_base_dir().path_join("bundle-root")
	var ui := base.path_join("Data/UI")
	assert(DirAccess.make_dir_recursive_absolute(ui)==OK)
	var entry := ui.path_join("Icon.unity3d")
	var source := FileAccess.open(entry,FileAccess.WRITE)
	source.store_string("fixture")
	source.close()
	var dest := base.path_join("output.zip")
	assert(archive.compress(ui,dest,base+"2").is_empty() and not FileAccess.file_exists(dest))
	var rebuilt:Dictionary = archive.compress(ui,dest,base+"/")
	assert(rebuilt.size>0 and rebuilt.md5==FileAccess.get_md5(dest))
	assert(archive.new().extract(dest,base.path_join("unpacked")))
	assert(FileAccess.get_sha256(base.path_join("unpacked/Data/UI/Icon.unity3d"))==FileAccess.get_sha256(entry))
	for row in manifest.extract:
		var job = archive.new()
		assert(job.start_verified(row.path,row.path+".stage",row.sha256))
		var ticks := 0
		while job.step():
			ticks += 1
		assert(job.done and not job.failed and ticks==int(row.ticks))
		assert(archive.new().extract(row.path,row.path+".sync"))
		for name in row.files:
			for suffix in [".stage",".sync"]:
				var path:String = (row.path+suffix).path_join(name)
				assert(FileAccess.get_sha256(path)==row.files[name],name)
	for row in manifest.bad:
		var destination:String = row.path+".reject"
		assert(not archive.new().start_verified(row.path,destination,row.sha256))
		assert(not DirAccess.dir_exists_absolute(destination))
	print("PASS ZIP sync and sliced extraction, UTF-8, empty files and invalid archives")
	var updater = load("res://src/infra/content/updater.gd").new()
	root.add_child(updater)
	var config := {"origin":args[0],"app_version":1}
	var store = updater.store
	assert(store.previous()==null)
	var started := Time.get_ticks_msec()
	await updater.start(config)
	assert(Time.get_ticks_msec()-started>=1900)
	assert(updater.status.phase=="ready" and updater.status.reason=="")
	var stable:Dictionary = store.previous()
	assert(stable.packs==manifest.packs)
	started = Time.get_ticks_msec()
	await updater.start(config)
	assert(Time.get_ticks_msec()-started>=9900)
	assert(updater.status.phase=="ready" and updater.status.reason=="verification actors")
	assert(store.previous()==stable and updater.active==stable)
	rejected(store,manifest.replacement)
	assert((await updater.outfit()).is_empty())
	rejected(store,manifest.packs.outfit)
	assert(not (await updater.outfit()).is_empty())
	var map:Dictionary = updater.assets.tables.maps["6"]
	var offline = load("res://src/infra/content/offline_maps.gd").new()
	var list:Dictionary = await offline.listing(updater,{"6":map})
	assert(list.missing.size()==1 and list.missing[0].id==6)
	var progress := {"done":0,"total":0}
	assert(await offline.download(updater,6,progress)=="download")
	assert(not offline.transferring)
	rejected(store,manifest.grid)
	assert(await offline.download(updater,6,progress)=="ok")
	assert(progress.done==progress.total and progress.done>0)
	assert((await offline.listing(updater,{"6":map})).missing.is_empty())
	DirAccess.remove_absolute(store.path(manifest.grid))
	started = Time.get_ticks_msec()
	for attempt in 2:
		progress = {"done":0,"total":0}
		var region:Dictionary = await updater.load_region(6,map,progress)
		assert(Time.get_ticks_msec()-started>=1900)
		assert(not updater.busy and not progress.has("request"))
		assert(region.id==6 and progress.done==progress.total and progress.done>0)
		assert(updater.loader.tiles([1])[1].get_size()==Vector2(2048,2048))
	started = Time.get_ticks_msec()
	assert((await updater.load_region(6,map,progress)).is_empty())
	assert(Time.get_ticks_msec()-started>=7900)
	assert(not updater.busy and updater.loader.tiles([1])[1].get_size()==Vector2(2048,2048))
	rejected(store,manifest.invalid_images)
	print("PASS ZIP updater truncation, fallback, optional retry, map retry and tile decode")
	updater.queue_free()
	await process_frame
	quit()

func rejected(store,item:Dictionary):
	var path:String = store.path(item)
	assert(not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".part"))
