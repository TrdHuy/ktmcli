extends SceneTree

class Cached extends "res://infra/content/cache_store.gd":
	var last := {}

	func previous():
		return last

	func verified(_path:String,_item:Dictionary) -> bool:
		return true

class Origin extends "res://infra/content/updater.gd":
	var doc := {}
	var png := PackedByteArray()
	var calls := []
	var offline := false

	func install(candidate:Dictionary,commit:bool,_measure=null) -> bool:
		assert(commit and store is Cached)
		store.last = candidate
		status.phase = "ready"
		return true

	func fetch(url:String,limit:int,_destination:="",_progress:Dictionary={}) -> Array:
		calls.append(url)
		if url=="catalog.json":
			return [JSON.stringify(doc).to_utf8_buffer()]
		assert(url=="loading.png" and limit==png.size())
		return [] if offline else [png]

func _initialize():
	call_deferred("verify")

func verify():
	const Startup = preload("res://infra/content/startup_image.gd")
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2 and OS.get_user_data_dir().begins_with(args[1]+"/"))
	var doc:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]+"/catalog.json"))
	var png := FileAccess.get_file_as_bytes(args[0]+"/loading.png")
	var item:Dictionary = doc.loading.duplicate()
	assert(Startup.valid(item) and Startup.matches(png,item))
	item.md5 = item.md5.to_upper()
	assert(Startup.matches(png,item))
	for invalid in [null,{},{"url":"../loading.png"},{"size":0},{"size":2.5},{"size":Startup.LIMIT+1},{"sha256":"g".repeat(64)},{"md5":"a"}]:
		var row = invalid if not invalid else item.merged(invalid,true)
		assert(not Startup.valid(row))
	assert(not Startup.save(item,PackedByteArray()))
	assert(not Startup.save(item.merged({"md5":"0".repeat(32)},true),png))
	assert(not Startup.save(item.merged({"sha256":"0".repeat(64)},true),png))
	assert(not FileAccess.file_exists(Startup.PATH))
	var legacy := args[1]+"/legacy.zip"
	var pack := ZIPPacker.new()
	assert(pack.open(legacy)==OK and pack.start_file("download_back.png")==OK)
	assert(pack.write_file(png)==OK and pack.close_file()==OK and pack.close()==OK)
	var prior := FileAccess.get_sha256(legacy)
	assert(not Startup.try_use(item.merged({"md5":"0".repeat(32)},true),legacy))
	var migrated := Startup.try_use(item,legacy)
	assert(migrated and migrated.get_width()>0 and migrated.get_height()>0)
	assert(FileAccess.get_sha256(legacy)==prior)
	assert(FileAccess.get_sha256(Startup.PATH)==item.sha256)
	assert(not FileAccess.file_exists(Startup.PATH+".part"))
	verify_inventory()
	var overwritten := FileAccess.open(legacy,FileAccess.WRITE)
	overwritten.store_string("replaced")
	overwritten.close()
	assert(Startup.try_use(item,legacy))
	assert(FileAccess.get_file_as_string(legacy)=="replaced")
	var client := Origin.new()
	root.add_child(client)
	client.settings = {"origin":"","app_version":1}
	client.doc = doc
	client.png = png.duplicate()
	assert(await client.loading_image(item,true))
	assert(client.calls.is_empty())
	assert(await client.loading_image(item,false))
	assert(client.calls==["loading.png"])
	client.calls.clear()
	# A failed download or staging write must never replace the verified image.
	client.offline = true
	assert(not await client.loading_image(item,false))
	assert(client.calls==["loading.png"] and FileAccess.get_sha256(Startup.PATH)==item.sha256)
	assert(await client.loading_image(item,true))
	assert(client.calls==["loading.png"])
	client.offline = false
	var staging := Startup.PATH+".part"
	assert(DirAccess.make_dir_recursive_absolute(staging)==OK)
	assert(not await client.loading_image(item,false))
	assert(FileAccess.get_sha256(Startup.PATH)==item.sha256)
	assert(DirAccess.remove_absolute(staging)==OK)
	client.calls.clear()
	# Force a cache miss even on native platforms, where a matching image wins.
	client.doc.loading.md5 = "0".repeat(32)
	client.png[0] ^= 1
	await client.start(client.settings)
	assert(client.status.phase=="error" and client.status.reason=="loading_image")
	assert(not client.busy and client.calls==["catalog.json","loading.png"])
	assert(FileAccess.get_sha256(Startup.PATH)==item.sha256)
	assert(not FileAccess.file_exists(Startup.PATH+".part"))
	# All required ZIPs are already present. A different loading checksum
	# still needs a download before the new catalog can become active.
	client.store = Cached.new()
	client.store.last = client.doc.duplicate(true)
	client.doc.loading = item.duplicate()
	client.png = png
	client.calls.clear()
	DirAccess.remove_absolute(Startup.PATH)
	await client.start(client.settings)
	assert(client.calls==["catalog.json","loading.png"])
	assert(client.status.phase=="ready" and FileAccess.get_sha256(Startup.PATH)==item.sha256)
	client.calls.clear()
	client.doc.loading.md5 = item.md5.to_lower()
	await client.start(client.settings)
	assert(client.calls==["catalog.json"])
	client.calls.clear()
	client.doc.loading.md5 = "0".repeat(32)
	await client.start(client.settings)
	assert(client.status.reason=="loading_image" and not client.busy)
	assert(client.store.last.loading.md5==item.md5.to_lower())
	client.free()
	print("PASS startup image ",migrated.get_size()," digest, legacy migration, native reuse, fresh download, failed update")
	quit()

func store_text(path:String,text:String):
	assert(DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file and file.store_string(text))
	file.close()

func verify_inventory():
	const Index = preload("res://infra/content/bundle_index.gd")
	const Version = preload("res://infra/content/release_xml.gd")
	var base := "user://content"
	var archive := "Data/UI.zip"
	var one := "Data/Loading.unity3d"
	var two := "Data/Second.unity3d"
	var source := '<UpdateList><NativeBundles Schema="1" Platform="Android" Version="2"><Group Name="%s" Sha256="%s"><Bundle Name="%s" Size="3" Sha256="%s"/><Bundle Name="%s" Size="4" Sha256="%s"/></Group></NativeBundles></UpdateList>'%[archive,"archive".sha256_text(),one,"new".sha256_text(),two,"keep".sha256_text()]
	var list := {"File":[],"Zip":[{"Name":archive,"IsFistDownload":true,"IsMap":false,"MD5":"old"}]}
	assert(Index.parse("<UpdateList/>".to_utf8_buffer(),list,"Android","2")==null)
	var groups = Index.parse(source.to_utf8_buffer(),list,"Android","2")
	assert(Index.parse(source.to_utf8_buffer(),list,"StandaloneWindows","2")==null)
	assert(Index.parse(source.to_utf8_buffer(),list,"Android","3")==null)
	for invalid in ["Data/../invalid.unity3d","Data/LOADING.unity3d","Data/Bad./a.unity3d"]:
		assert(Index.parse(source.replace(two,invalid).to_utf8_buffer(),list,"Android","2")==null)
	# The verified loading PNG lives outside the installed member set.
	var plan := Index.plan(groups,base,{})
	assert(plan.archives[archive]=="archive".sha256_text() and plan.files.is_empty())
	var target := base.path_join(one)
	var part := base.path_join("stage.part")
	store_text(target,"old")
	store_text(base.path_join(two),"keep")
	plan = Index.plan(groups,base,list)
	assert(plan.archives[archive]==null and plan.files.size()==1 and plan.files[0].Name==one)
	store_text(part,"bad")
	assert(not Index.install(part,target,"new".sha256_text(),3))
	assert(FileAccess.get_file_as_string(target)=="old")
	store_text(part,"new")
	assert(Index.install(part,target,"new".sha256_text(),3) and not FileAccess.file_exists(part))
	assert(Index.plan(groups,base,list).files.is_empty())
	assert(DirAccess.remove_absolute(base.path_join(two))==OK)
	plan = Index.plan(groups,base,list)
	assert(plan.files.size()==1 and plan.files[0].Name==two)
	var local := {"Application":{"VerCode":"1"},"Resource":{"VerCode":"7"},"LoadingResourceScreen":{"MD5":"abcdef"}}
	for pair in [["7","ABCDEF",Version.Decision.PLAY],["8","abcdef",Version.Decision.RESOURCES],
			["7","654321",Version.Decision.SCREEN],["8","654321",Version.Decision.BOTH]]:
		var remote := local.duplicate(true)
		remote.Resource.VerCode = pair[0]
		remote.LoadingResourceScreen.MD5 = pair[1]
		assert(Version.decide(local,remote)==pair[2])
	print("PASS bootstrap isolation, changed member, missing member, replacement and update choices")
