# Gói nội dung, ảnh và âm thanh, so với kết quả của bản C# gốc. scripts/compare_reference.py gọi với "--<loại> <file>".
extends "../parts/suite.gd"

const Catalog = preload("res://src/infra/content/catalog.gd")

const KINDS := {"versions":"compare_versions",
	"lifetime":"compare_lifetime",
	"archive":"compare_archive",
	"pcm":"compare_pcm",
	"speech":"compare_speech",
	"catalogs":"compare_catalogs",
	"visuals":"compare_visuals",
	"regions":"check_regions",
	"tiles":"compare_tiles",
	"windows":"compare_windows"}

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not KINDS.has(args[0].trim_prefix("--")):
		push_error("Cách dùng: -- --<loại> <file>")
		quit(1)
		return
	await call(KINDS[args[0].trim_prefix("--")],args[1])

func compare_versions(path:String):
	check_manifest_delta()
	const Release = preload("res://src/infra/content/release_xml.gd")
	var baseline := Release.parse(FileAccess.get_file_as_bytes(path.get_base_dir().path_join("built-in.xml")),true)
	assert(not baseline.is_empty() and Release.decide(baseline,baseline)==Release.Decision.PLAY)
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		var local := Release.parse(row.local.to_utf8_buffer(),true)
		var remote := Release.parse(row.remote.to_utf8_buffer(),true)
		assert(Release.decide(local,remote)==row.action)
		preload("res://tests/update_choice.gd").run(Catalog,Release.Decision,local,remote,row.action)
		assert(Release.installed(local,remote)==(local if int(local.Application.VerCode)>int(remote.Application.VerCode) else remote))
		assert(Release.parse(Release.encode(local).to_utf8_buffer(),true)==local)
		assert(local.URL=="test&sample" and local.UpdateInfo.has("ChangePasswordSDK")==(count%2==0))
		var manifest := Release.parse(row.manifest.to_utf8_buffer(),false)
		assert(Release.parse(Release.encode(manifest).to_utf8_buffer(),false)==manifest)
		assert(Release.description(local)==row.text)
		const Index = preload("res://src/infra/content/bundle_index.gd")
		var previous := Release.parse(row.previous.to_utf8_buffer(),false)
		var groups = Index.parse(row.manifest.to_utf8_buffer(),manifest,"Android","2")
		assert(groups!=null and groups.has("base.zip"))
		var plan := Index.plan(groups,row.home,previous)
		assert(plan.archives["base.zip"]==row.archive)
		assert(plan.files.map(func(member): return member.Name)==row.picked)
		var diff := Release.delta(previous,manifest,plan)
		assert(diff.File.size()==manifest.File.size()+row.picked.size())
		assert(diff.Zip.size()==manifest.Zip.size()-(1 if row.archive==null else 0))
		assert(Release.delta(manifest,manifest)=={"File":[],"Zip":[]})
		if count==0:
			assert(Index.parse(row.manifest.to_utf8_buffer(),manifest,"Android","3")==null)
			for path_case in ["../test.unity3d","Data/../test.unity3d","Data/bad /test.unity3d","Data/file.exe"]:
				assert(Index.parse(row.manifest.replace("Data/test.unity3d",path_case).to_utf8_buffer(),manifest,"Android","2")==null)
			var data := {"Zip":[{"IsMap":true,"Flag":1},{"IsMap":true,"Flag":2},{"IsMap":false,"Flag":1}]}
			var maps := {"1":{"ImageFolder":"Data/Resources/Map/sample/Image"}}
			assert(Release.missing_maps(data,maps,row.home)==[data.Zip[0]])
			assert(DirAccess.make_dir_recursive_absolute(row.home.path_join("Data/Resources/Map/sample"))==OK)
			assert(Release.missing_maps(data,maps,row.home).is_empty())
			var tmp:String = row.home.path_join("stage")
			var target:String = row.home.path_join("test/target")
			var stream := FileAccess.open(tmp,FileAccess.WRITE)
			stream.store_buffer(PackedByteArray([1,2]))
			stream.close()
			assert(not Index.install(tmp,target,row.archive,1) and FileAccess.file_exists(tmp))
			assert(Index.install(tmp,target,row.archive,2) and Index.matches(target,row.archive,2))
		var first := Release.initial(manifest)
		assert(first.bytes==row.size and first.items.size()==row.count)
		if not manifest.File.is_empty():
			first.items[0].ID = -1
			assert(manifest.File[0].ID==0)
		count += 1
	assert(Release.parse("<UpdateList><Zip /></UpdateList>".to_utf8_buffer(),false).is_empty())
	assert(Release.parse("<Config />".to_utf8_buffer(),true).is_empty())
	print("PASS release XML ",count)
	quit()

func check_manifest_delta():
	const Release = preload("res://src/infra/content/release_xml.gd")
	var empty := {"File":[],"Zip":[]}
	var file := {"ID":4,"Name":"a","MD5":"abc","FileSize":1}
	var pack := {"ID":4,"Name":"b.zip","MD5":"def","IsFistDownload":false,"FileSize":8}
	var local := {"File":[file],"Zip":[pack]}
	var next_file := file.duplicate()
	next_file.MD5 = "ABC"
	var next_pack := pack.duplicate()
	next_pack.MD5 = "xxx"
	var remote := {"File":[next_file],"Zip":[next_pack]}
	assert(Release.delta({},local)==local)
	assert(Release.delta(local,local)==empty)
	assert(Release.delta(local,remote)==remote)
	assert(Release.delta(local,empty)==empty)
	var incoming := local.duplicate(true)
	incoming.File[0].ID = 5
	incoming.Zip[0].ID = 7
	assert(Release.delta(local,incoming)==incoming)
	incoming = local.duplicate(true)
	incoming.File[0].Name = "c"
	incoming.File[0].FileSize = 8
	incoming.Zip[0].IsFistDownload = true
	assert(Release.delta(local,incoming)==empty)
	var duplicates := {"File":[file,next_file],"Zip":[pack,next_pack]}
	assert(Release.delta(duplicates,remote)==remote)
	assert(Release.delta(duplicates,local)==empty)
	assert(Release.delta(remote,duplicates)==local)
	var repeated := {"File":[file,file],"Zip":[pack,pack]}
	assert(Release.delta(remote,repeated)==repeated)
	assert(Release.delta({"File":[file]},local)=={"File":[],"Zip":[pack]})
	assert(Release.parse("<html />".to_utf8_buffer(),false).is_empty())
	var bundle := {"ID":2,"Name":"Data/First.zip","MD5":"abc","IsMap":true,
		"Flag":55,"IsFistDownload":true,"FileSize":2147483647}
	var all := {"File":[{"ID":1,"Name":"file","MD5":"a","FileSize":10,"IsEncryption":true}],"Zip":[bundle]}
	var diff := Release.delta({},all,{"archives":{"Data/First.zip":"1".repeat(64)}})
	assert(diff.Zip[0].NativeSha256=="1".repeat(64) and not bundle.has("NativeSha256"))
	var encoded := Release.encode(diff)
	assert("NativeSha256" not in encoded and Release.parse(encoded.to_utf8_buffer(),false)==all)
	var first := Release.initial(diff)
	assert(first.items.size()==2 and first.bytes==2147483657)
	first.items[0].Name = "other"
	assert(diff.File[0].Name=="file")
	var definitions := {"55":{"ImageFolder":"Data/Resources/Map/MixedCase/Image"}}
	assert(Release.missing_maps(all,definitions,"",["mixedcase"]).is_empty())
	assert(Release.missing_maps(all,definitions,"",["MixedCase"])==[bundle])
	assert(Release.missing_maps(all,definitions,"",[])==[bundle])
	assert(Release.missing_maps(all,{},"",[]).is_empty())
	print("PASS manifest delta, independent IDs, deferred zip, path, size, case and duplicates")

func compare_lifetime(path:String):
	check_retirement()
	const Lifetime = preload("res://src/infra/content/lifetime.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var gate := Lifetime.new()
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		if count%12==0:
			gate = Lifetime.new()
		match int(row.action):
			0: gate.begin()
			1: gate.finish()
			2,3,4: gate.request(int(row.action)-2)
			_: assert(gate.take()==row.taken)
		assert(gate.retired==row.Retired and (gate.pending!=0)==row.HasPendingRequests)
		count += 1
	print("PASS bundle requests ",count)
	quit()

func check_retirement():
	const Lifetime = preload("res://src/infra/content/lifetime.gd")
	var gate := Lifetime.new()
	gate.begin()
	gate.begin()
	gate.request(Lifetime.Mode.DESTROY)
	assert(gate.retired and gate.take()==Lifetime.Mode.NONE)
	gate.request(Lifetime.Mode.KEEP)
	gate.finish()
	assert(gate.take()==Lifetime.Mode.NONE)
	gate.finish()
	assert(gate.take()==Lifetime.Mode.DESTROY)
	gate.request(Lifetime.Mode.DESTROY)
	assert(gate.take()==Lifetime.Mode.NONE)
	gate = Lifetime.new()
	gate.begin()
	gate.request(Lifetime.Mode.KEEP)
	assert(not gate.retired and gate.take()==Lifetime.Mode.NONE)
	gate.finish()
	assert(gate.take()==Lifetime.Mode.KEEP)
	gate.request(Lifetime.Mode.DESTROY)
	assert(gate.retired and gate.take()==Lifetime.Mode.NONE)
	print("PASS request purge, final release and cache retention")

func compare_archive(path:String):
	const Archive = preload("res://src/infra/content/archive.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var folder := ""
	for name in ["../bad","/bad","C:/bad","dir/../bad","dir//file","dir./file"]:
		assert(Archive.clean(name)=="")
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		if folder!=row.path+".stage":
			folder = row.path+".stage"
			var job := Archive.new()
			assert(not job.start_verified(row.path,folder,"0".repeat(64)))
			assert(not DirAccess.dir_exists_absolute(folder))
			assert(job.start_verified(row.path,folder,FileAccess.get_sha256(row.path)))
			var ticks := 0
			while job.step():
				ticks += 1
			assert(ticks==2 and not job.failed)
			var extra := FileAccess.open(folder.path_join("ignored.txt"),FileAccess.WRITE)
			extra.close()
			var rebuilt := folder+".zip"
			var info := Archive.compress(folder,rebuilt)
			assert(info.size>0 and info.md5==FileAccess.get_md5(rebuilt))
			assert(Archive.new().extract(rebuilt,folder+"-copy"))
			assert(not FileAccess.file_exists((folder+"-copy").path_join("ignored.txt")))
		for current in [folder,folder+"-copy"]:
			assert(FileAccess.get_sha256(current.path_join(row.name))==row.digest,str(count))
		count += 1
	print("PASS zip files ",count)
	quit()

func compare_pcm(path:String):
	const Pcm = preload("res://src/infra/content/pcm.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		var raw := Marshalls.base64_to_raw(row.raw)
		var meta := Pcm.inspect(raw)
		var stream := Pcm.stream(raw)
		if row.values==null:
			assert(meta.is_empty() and stream==null)
		else:
			assert(meta.rate==row.hz and meta.channels==row.ch)
			var values := Pcm.samples(raw,meta)
			assert(values==PackedFloat32Array(row.values))
			assert(stream.mix_rate==row.hz and stream.stereo==(row.ch==2))
			assert(stream.data.size()==2*values.size())
			for i in values.size():
				assert(abs(stream.data.decode_s16(i*2)/32768.0-values[i])<=1.0/32768)
		count += 1
	print("PASS PCM samples ",count)
	quit()

func compare_speech(path:String):
	const Speech = preload("res://src/infra/content/speech.gd")
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		assert(Speech.encode(PackedFloat32Array([row.sample]))[0]==row.encoded)
		assert(Speech.decode(PackedByteArray([row.input]),row.gain)[0]==PackedFloat32Array([row.output])[0])
		count += 1
	var clip := Speech.playback(PackedByteArray([0,127,254,255]))
	assert(not clip.stereo and clip.mix_rate==44100)
	assert(clip.data.decode_s16(0)==-32512 and clip.data.decode_s16(2)==0 and clip.data.decode_s16(6)==32767)
	print("PASS voice samples ",count)
	quit()

func compare_catalogs(path:String,kind:="catalogs"):
	const Loader = preload("res://src/infra/content/asset_loader.gd")
	const Checks = preload("res://tests/contracts.gd")
	var names := ["maps","atlas","colonies","cross","titles","offices","mantles","ranks","trades","settings"]
	var records:Dictionary
	if kind=="visuals":
		names = ["portraits","factions","effects","elements","prayers","circle","monsters","clips","actions","cues","glow"]
		records = Loader.visuals(FileAccess.get_file_as_bytes(path.get_base_dir()+"/visuals.json"))
		assert(Loader.visuals("{}".to_utf8_buffer()).is_empty())
		assert(records.parts.MaleHead["1"]=="helm11" and records.parts.FemaleHead["1"]=="helm01")
		assert(records.parts.MaleWeapon["1"]=="danshoujian01" and records.parts.Rider["1"]=="horse01")
		var look = preload("res://src/game/presentation.gd")
		assert(look.elements(records.elements)[3].name==records.elements.Water.Name)
		assert(look.voice(records.cues,true,"Female-FreeRun")==records.cues.female.FreeRun.SoundName)
		assert(look.style(records.glow,999,999,-1)==look.style(records.glow,-1,0,0))
		for key in records.glow:
			for element in 6:
				for level in 17:
					var style:Dictionary = look.style(records.glow,int(key),element,level)
					var row:Dictionary = records.glow[key].EffectsBySeries[str(element)].EffectsByLevel[str(level)]
					assert(style.threshold==row.BodyGlowThreshold and is_equal_approx(style.star.a,row.StarAlpha))
		assert(look.style(records.glow,11,5,18)==look.style(records.glow,11,5,16))
	else:
		records = Loader.tables(FileAccess.get_file_as_bytes(path.get_base_dir()+"/tables.json"))
		assert(Loader.tables("{}".to_utf8_buffer()).is_empty())
		# The reference parses the rules of the sample map.
		records.settings = records.rules["6"]
	var samples := FileAccess.open(path,FileAccess.READ)
	for key in names:
		var expected = JSON.parse_string(samples.get_line())
		if not records.has(key) or not Checks.equal(records[key],expected):
			print("FAIL ",kind," ",key)
			quit(1)
			return
	print("PASS ",kind," ",names.size())
	quit()

func check_regions(folder:String):
	const Region = preload("res://src/infra/content/region.gd")
	var updater = preload("res://src/infra/content/updater.gd").new()
	root.add_child(updater)
	updater.settings = {"origin":"http://127.0.0.1:41980/"}
	updater.active = {"version":"test"}
	var loader = preload("res://src/infra/content/asset_loader.gd").new()
	var terrain = preload("res://src/game/world/terrain.gd").new()
	var zip := ZIPReader.new()
	assert(zip.open(folder+"/http/v2/world.zip")==OK)
	var tables:Dictionary = loader.tables(zip.read_file("tables.json"))
	zip.close()
	var count := 0
	for id in tables.maps:
		var info:Dictionary = tables.maps[id]
		var doc = JSON.parse_string(FileAccess.get_file_as_string(folder+"/regions/"+id+".json"))
		assert(Region.valid(doc,int(id)),str([id,doc.side,Region.item(doc.grid),Region.item(doc.images)]))
		var data:Dictionary = Region.unpack(doc,folder+"/"+doc.grid.url)
		assert(not data.is_empty())
		terrain.configure(data,info)
		var size := Vector2(info.HorizontalCount,info.VerticalCount)*2048
		var ids:Array = terrain.plan(Vector2.ZERO,Rect2(Vector2(0,-size.y),size))
		assert(ids.size()==int(info.HorizontalCount*info.VerticalCount))
		assert(loader.switch_images(folder+"/"+doc.images.url,ids.size()))
		var tile:int = ids.back()
		var textures:Dictionary = loader.tiles([tile])
		assert(textures.has(tile) and textures[tile].get_size()==Vector2(2048,2048))
		assert(terrain.positions[tile].end.x==size.x)
		assert(not terrain.walkable(Vector2(-10,0)))
		assert(not terrain.walkable(Vector2(terrain.extent)*20))
		doc.grid.url = "regions/../outside.zip"
		assert(not Region.valid(doc,int(id)))
		count += 1
	for id in [1,6,1]:
		var progress := {"done":0,"total":0}
		var loaded:Dictionary = await updater.load_region(id,tables.maps[str(id)],progress)
		assert(progress.done>0 and progress.done==progress.total and not progress.has("request"))
		assert(loaded.id==id and updater.loader.tiles([1]).size()==1)
	assert((await updater.load_region(999999,tables.maps["6"],{"done":0})).is_empty())
	assert(updater.loader.tiles([1]).size()==1)
	terrain.free()
	updater.queue_free()
	await process_frame
	print("PASS map loading ",count," maps, last tile, HTTP 1/6/1, invalid descriptor")
	quit()

func compare_visuals(path:String):
	await compare_catalogs(path,"visuals")

func compare_tiles(path:String):
	var suite = preload("res://tests/map_window.gd")
	print("PASS map windows ",suite.compare(path,preload("res://src/game/world/map_layers.gd").new(),
		preload("res://src/infra/content/map_tiles.gd").new()))
	quit()

func compare_windows(path:String):
	var suite = preload("res://tests/windows.gd")
	suite.manifest(preload("res://src/infra/content/release_xml.gd"))
	print("PASS Windows resources ",suite.check(path,preload("res://src/infra/content/legacy_bundle.gd")))
	quit()
