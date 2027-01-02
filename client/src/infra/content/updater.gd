extends Node
const Buffers = preload("browser_buffers.gd")
const Catalog = preload("catalog.gd")
const Loader = preload("asset_loader.gd")
var store = preload("cache_store.gd").new()
var loader = Loader.new()
var status := {"phase":"idle","version":"","reason":""}
var assets := {}
var active := {}
var settings := {}
var busy := false
var meter = preload("download_meter.gd").new()
var background:Texture2D

func download_status() -> Dictionary:
	var data := status.duplicate()
	data.erase("measure")
	if data.has("pack_retry") and data.get("archive_error",false):
		data.opening_zip = true
		data.progress = meter.opening_archive()
	else:
		data.progress = meter.snapshot(Time.get_ticks_msec())
	data.app = settings.get("app_version",0)
	data.background = data.get("background",background)
	return data

const Startup = preload("startup_image.gd")

func loading_image(item,native:bool,measure=null) -> Texture2D:
	if not Startup.valid(item):
		return null
	if native:
		var old = store.previous()
		var legacy:String = store.path(old.packs.world) if Catalog.valid(old,settings.app_version) else ""
		var cached := Startup.try_use(item,legacy)
		if cached:
			if measure!=null:
				measure.hits = measure.get("hits",0)+1
			return cached
	var result := await fetch(settings.origin+item.url,int(item.size),"",{"measure":measure} if measure!=null else {})
	return null if result.is_empty() else Startup.save(item,result[0])

func fetch(url:String,limit:int,destination:="",progress:Dictionary={}) -> Array:
	var transfer := preload("resource_request.gd").new()
	transfer.optional = progress.get("optional",false)
	transfer.patience_ms = progress.get("patience_ms",0)
	add_child(transfer)
	var answer := await transfer.read(url,limit,destination,progress)
	transfer.queue_free()
	return answer

# Map entry and an optional offline download may need the same archive.
var fetching := {}

func ensure(item:Dictionary,progress:Dictionary={}) -> bool:
	progress.erase("response_code")
	var key:String = item.sha256.to_lower()
	while fetching.has(key):
		# Wait on this attempt, even if a caller starts a new attempt before
		# the next frame. A failed batch must not retry once per waiter.
		var owner:Dictionary = fetching[key]
		while not owner.done:
			if owner.progress.has("request"):
				progress.waiting_bytes = clampi(owner.progress.request.get_downloaded_bytes(),0,int(item.size))
			elif owner.progress.has("waiting_bytes"):
				progress.waiting_bytes = clampi(owner.progress.waiting_bytes,0,int(item.size))
			await get_tree().process_frame
		progress.erase("waiting_bytes")
		if progress.has("scope") and progress.scope.retired:
			return false
		# Recheck the installed ZIP after a map transition. Never pass the
		# old request's failure to the next scene as its own retry prompt.
		if owner.progress.has("scope") and owner.progress.scope.retired:
			continue
		# Lượt tải trước hỏng thì người đang chờ tự tải lấy, không nhận lỗi của nó.
		if not owner.ok and owner.progress.has("ahead") and not progress.has("ahead"):
			continue
		if owner.size==item.size and owner.url==item.get("url",""):
			if owner.has("response_code"):
				progress.response_code = owner.response_code
			if owner.ok and progress.has("measure"):
				progress.measure.hits = progress.measure.get("hits",0)+1
			return owner.ok
	var attempt := {"progress":progress,"size":item.size,"url":item.get("url",""),"done":false}
	fetching[key] = attempt
	var ok := await ensure_file(item,progress)
	if progress.has("response_code"):
		attempt.response_code = progress.response_code
	attempt.ok = ok
	attempt.done = true
	fetching.erase(key)
	return ok

func pack_cache():
	return preload("browser_pack_cache.gd").new() if OS.has_feature("web") else null

func ensure_file(item:Dictionary,progress:Dictionary={}) -> bool:
	var file:String = store.path(item)
	const Check = preload("pack_check.gd")
	# Gói không bắt buộc tải trong lúc đang chơi, nên băm ở luồng nền.
	var quiet:bool = progress.get("optional",false)
	if await Check.passes(file,item) if quiet else store.verified(file,item):
		if progress.has("measure"):
			progress.measure.hits = progress.measure.get("hits",0)+1
		print("CACHE ",item.url)
		return true
	var part := file+".part"
	var lease = pack_cache()
	var cached:bool = lease!=null and await lease.acquire(get_tree(),item,file)
	var received := cached
	if not cached:
		if lease:
			progress.pack_deadline = lease.deadline
		var result := await fetch(settings.origin+item.url,int(item.size),part,progress)
		progress.erase("pack_deadline")
		received = not result.is_empty()
	var checked:bool = received and quiet and await Check.passes(part,item)
	var verified:bool = received and (checked or not quiet) and preload("bundle_index.gd").install(part,file,item.sha256,int(item.size),progress,checked)
	if not verified and FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)
	if lease and progress.has("scope"):
		# A scene pack is one pose. Its actor stays frozen until this returns (#245).
		lease.finish(verified)
	elif lease:
		# A browser cache write may span frames after the HTTP observer
		# has detached. Keep verified bytes visible without completing the item.
		if verified:
			progress.waiting_bytes = int(item.size)
		await lease.release(get_tree(),verified)
		progress.erase("waiting_bytes")
	if not verified:
		print("PACK_FAILED ",item.url," code=",progress.get("response_code",0)," received=",received)
		return false
	if cached and progress.has("measure"):
		progress.measure.hits = progress.measure.get("hits",0)+1
	print("VERIFIED ",item.url)
	return true

const MAX_RETRIES := 5
const RETRY_DELAY := 2.0

# Mandatory downloads and map transfers permit five retries. A map
# decode failure stops on the fifth attempt, including the initial one.
func required_pack(item:Dictionary,check_zip:=false) -> bool:
	for attempt in range(1,MAX_RETRIES+2):
		if attempt>1:
			status.pack_retry = {"attempt":attempt-1,"limit":MAX_RETRIES}
			if meter.transfer.get("archive_error",false):
				status.archive_error = true
			await get_tree().create_timer(RETRY_DELAY).timeout
			status.erase("pack_retry")
			status.erase("archive_error")
		meter.transfer.erase("archive_error")
		meter.begin(item,Time.get_ticks_msec())
		meter.transfer.required_zip = check_zip
		var ready := await ensure(item,meter.transfer)
		meter.transfer.erase("required_zip")
		if ready:
			return true
		if meter.transfer.get("response_code")==404:
			break
	return false

signal update_answer(accepted:bool)

# Hai bộ nhân vật dựng sẵn trong base/ có thêm bản ASTC (KiemTheMobile#361). Chỉ mục ghi mã của gói PNG gốc: khác gói trong danh mục
# thì bản ASTC là hình cũ, dùng PNG. Mục được gắn vào danh mục để lần mở không có mạng còn biết gói nào đang ở trong máy.
func pack_base(doc:Dictionary):
	for id in doc.packs:
		doc.packs[id].erase(Loader.ASTC)
	if not loader.keeps_astc():
		return
	var response := await fetch(settings.origin+"regions/base."+Loader.ASTC+".json",65536,"",{"optional":true,"patience_ms":kit_patience_ms})
	var index = JSON.parse_string(response[0].get_string_from_utf8()) if response else null
	for id in ["actors","outfit"]:
		var row = index.get(id) if index is Dictionary else null
		if doc.packs.has(id) and row is Dictionary and row.get("source") is String and row.source==doc.packs[id].sha256 and preload("region.gd").item(row.get("item")):
			doc.packs[id][Loader.ASTC] = row.item

# Bỏ bản ASTC của một nhóm để dùng PNG. Trả false khi nhóm đó đang dùng PNG sẵn.
func plain_pack(doc:Dictionary,id:String,reason:String) -> bool:
	if not doc.packs[id].has(Loader.ASTC):
		return false
	print("TEXTURE_FALLBACK ",id," reason=",reason)
	return doc.packs[id].erase(Loader.ASTC)

# Tải bản ASTC một lần. Hỏng thì chuyển nhóm đó sang gói PNG, đã có sẵn trong máy thì xong luôn.
func packed_ready(doc:Dictionary,id:String) -> bool:
	var item := Catalog.pack(doc,id)
	if is_same(item,doc.packs[id]):
		return false
	meter.begin(item,Time.get_ticks_msec())
	meter.transfer.required_zip = true
	var ready := await ensure(item,meter.transfer)
	meter.transfer.erase("required_zip")
	if ready:
		return true
	plain_pack(doc,id,"download")
	meter.total += int(doc.packs[id].size)-int(item.size)
	meter.transfer.total = meter.total
	return store.verified(store.path(doc.packs[id]),doc.packs[id])

func answer_update(accepted:bool) -> bool:
	if not busy or status.phase!="confirm":
		return false
	status.phase = "checking"
	update_answer.emit(accepted)
	return true

var pending_storage := {}

func synchronize_storage():
	return await preload("browser_storage.gd").flush(get_tree())

func flush_ready():
	status = {"phase":"config","version":pending_storage.version,"reason":"","percent":100}
	if await synchronize_storage():
		status = pending_storage
		pending_storage = {}
	else:
		status = {"phase":"error","version":pending_storage.version,"reason":"browser_storage"}

func browser_manifest() -> bool:
	return OS.has_feature("web")

func retry_nonce() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func boot_stage(measure,stage:String):
	if measure!=null:
		if not measure.has("boot_stages"):
			measure.boot_stages = []
		measure.boot_stages.append([stage,Time.get_ticks_msec()])

func start(config:Dictionary,measure=null,interactive:=false):
	if busy:
		return
	busy = true
	if not pending_storage.is_empty():
		await flush_ready()
		busy = false
		return
	settings = config.duplicate()
	meter.plan([])
	var manifest:String = settings.origin+"catalog.json"
	if interactive and status.get("web_retry",false):
		manifest += "?retry="+retry_nonce().uri_encode()
	status = {"phase":"checking","version":"","reason":""}
	var request := {"measure":measure} if measure!=null else {}
	var result := await fetch(manifest,65536,"",request)
	var doc = null
	if not result.is_empty():
		doc = Catalog.decode(result[0])
	if Catalog.requires_app(doc,settings.app_version):
		status = {"phase":"error","version":"","reason":"app_update","minimum":int(doc.min_app)}
		if doc.get("new_version_hint") is String:
			status.hint = doc.new_version_hint.strip_edges()
		busy = false
		return
	var reason := "catalog"
	var exhausted := false
	if Catalog.valid(doc,settings.app_version):
		boot_stage(measure,"manifest_ready")
		kit = {}
		read_kit_index(kit)
		reason = ""
		var previous = store.previous()
		if interactive and Catalog.needs_confirmation(previous,doc,settings.app_version):
			status.phase = "confirm"
			if not await update_answer:
				status.phase = "cancelled"
				busy = false
				return
		await pack_base(doc)
		var missing := []
		var names := {}
		for id in Catalog.required(doc.packs):
			var item := Catalog.pack(doc,id)
			names[item.url] = id
			if not store.verified(store.path(item),item):
				missing.append(item)
			else:
				print("CACHE ",item.url)
		while not kit.has("index"):
			await get_tree().process_frame
		var pictures := missing_kit(kit.index)
		if doc.has("loading") and (missing or pictures or Startup.changed(previous,doc.loading)):
			background = await loading_image(doc.loading,Startup.native_cache(),measure)
			if not background:
				status = {"phase":"error","version":"","reason":"loading_image"}
				busy = false
				return
		elif (missing or pictures) and not missing.has(doc.packs.world):
			background = Startup.decode(Startup.embedded(store.path(doc.packs.world)))
		meter.plan(missing+pictures.values())
		if measure!=null:
			measure.hits = measure.get("hits",0)+Catalog.required(doc.packs).size()-missing.size()
			meter.transfer.measure = measure
		if missing:
			boot_stage(measure,"update_begin")
		for item in missing:
			var id:String = names[item.url]
			status.phase = "loading "+id
			if not await packed_ready(doc,id) and not await required_pack(doc.packs[id],true):
				if meter.transfer.get("response_code")==404:
					status = {"phase":"error","version":"","reason":"missing_pack"}
					background = null
					busy = false
					return
				exhausted = true
				reason = "verification "+id
				break
			meter.finish()
			status.opening_zip = true
			await get_tree().process_frame
			status.erase("opening_zip")
			if id=="world" and not doc.has("loading"):
				background = Startup.decode(Startup.embedded(store.path(item)))
		if reason.is_empty() and pictures:
			kit.stalled = not await download_kit(pictures)
		if reason.is_empty() and not await install(doc,true,measure):
			reason = "activation"
	if not reason.is_empty():
		var old = store.previous()
		if not Catalog.valid(old,settings.app_version) or not await install(old,false,measure):
			status = {"phase":"error","version":"","reason":reason}
			if reason=="catalog":
				status.response_code = request.get("response_code",0)
				if interactive and browser_manifest():
					status.web_retry = true
			if exhausted:
				status.reason = "pack_exhausted"
				status.attempts = MAX_RETRIES+1
				if meter.transfer.get("archive_error",false):
					status.archive_error = true
		else:
			status.reason = reason
	if status.phase=="ready" and OS.has_feature("web"):
		pending_storage = status
		await flush_ready()
	print("CONTENT phase=",status.phase," version=",status.version," reason=",status.reason)
	background = null
	busy = false

const Kit = preload("interface_kit.gd")
# Máy chưa đủ gói hình thì tải hết trong màn tải, chậm mấy cũng chờ. Đứng yên quá hạn này thì vào game với giao diện cũ, phần tải
# chạy tiếp và lần mở sau dùng được ngay.
var kit_patience_ms := 8000
# Việc tải bộ hình của lần mở này: index, stalled, rồi packs và extras.
var kit := {}

# job.index có khi xong: nội dung ui.json, null khi nguồn không có.
func read_kit_index(job:Dictionary):
	var response := await fetch(settings.origin+"regions/ui.json",65536,"",{"optional":true,"patience_ms":kit_patience_ms})
	job.index = JSON.parse_string(response[0].get_string_from_utf8()) if response else null

# Tên nhóm -> gói chưa có trong máy. Không băm gói đã có: fetch_kit() sẽ kiểm, làm hai lần thì mở app chậm.
func missing_kit(index) -> Dictionary:
	var packs := Kit.wanted(index)
	if packs:
		packs.merge(Kit.extras(index))
	for group in packs.keys():
		if FileAccess.file_exists(store.path(packs[group])):
			packs.erase(group)
	return packs

# Tải lần lượt: mạng là chỗ nghẽn nên tải song song không nhanh hơn, mà thanh tiến độ chỉ có một file một lúc. Trả false khi mạng
# đứng yên. Nguồn thiếu một gói thì bỏ qua gói đó, các nhóm khác vẫn dùng được.
func download_kit(packs:Dictionary) -> bool:
	meter.transfer.optional = true
	meter.transfer.patience_ms = kit_patience_ms
	for group in packs:
		status.phase = "loading ui"
		meter.begin(packs[group],Time.get_ticks_msec())
		meter.file = group+".zip"
		if await ensure(packs[group],meter.transfer):
			meter.finish()
		elif meter.transfer.get("response_code",0)==0:
			return false
	return true

# job.packs có khi xong: tên nhóm -> gói đã kiểm trong máy, rỗng khi nguồn không có hoặc tải hỏng. Nhóm trong EXTRAS xong thì vào
# job.extras. job.rows là các món đã đọc. Gói có sẵn thì kiểm và đọc ở luồng nền trong lúc luồng chính đọc cấu hình.
func fetch_kit(job:Dictionary):
	if not job.has("index"):
		await read_kit_index(job)
	var packs := Kit.wanted(job.index)
	var extras := Kit.extras(job.index) if packs else {}
	job.extras = {}
	job.checking = true
	job.rows = await read_kit(packs.merged(extras),true)
	job.erase("checking")
	for group in packs:
		if not await take_group(job,group,packs[group]):
			packs = {}
			extras = {}
			break
	# Nhóm có sẵn đi trước, để một nhóm còn phải tải không giữ các nhóm đã xong lại.
	for group in extras:
		if job.rows.has(group):
			job.extras[group] = extras[group]
	job.packs = packs
	for group in extras:
		if not job.extras.has(group) and await take_group(job,group,extras[group]):
			job.extras[group] = extras[group]

# Nhóm chưa có trong bảng món thì tải rồi đọc.
func take_group(job:Dictionary,group:String,item:Dictionary) -> bool:
	if job.rows.has(group):
		return true
	if not await ensure(item,{"optional":true,"patience_ms":kit_patience_ms}):
		return false
	job.rows.merge(await read_kit({group:item},false))
	return job.rows.has(group)

func read_kit(packs:Dictionary,verify:bool) -> Dictionary:
	var work := preload("kit_check.gd").new()
	for group in packs:
		if FileAccess.file_exists(store.path(packs[group])):
			work.files[group] = store.path(packs[group])
			if verify:
				work.items[group] = packs[group]
	if work.files:
		await preload("background_jobs.gd").run(work)
	if verify:
		for group in work.rows:
			print("CACHE ",packs[group].url)
	return work.rows

# Hết hạn chờ thì vẫn đợi phần kiểm gói có sẵn, vì phần đó không phụ thuộc mạng.
func take_kit(job:Dictionary,patience:int) -> Dictionary:
	var limit := Time.get_ticks_msec()+patience
	while not job.has("packs") and (job.has("checking") or Time.get_ticks_msec()<limit):
		await get_tree().process_frame
	var result := {}
	for group in job.get("packs",{}).keys()+(job.extras.keys() if job.get("packs") else []):
		result[group] = job.rows[group]
	return result

func install(doc:Dictionary,commit:bool,measure=null) -> bool:
	if not commit:
		for id in Catalog.required(doc.packs):
			if not store.verified(store.path(Catalog.pack(doc,id)),Catalog.pack(doc,id)):
				return false
	var candidate = Loader.new()
	status = {"phase":"config","version":doc.version,"reason":"" if commit else "fallback","percent":0}
	await get_tree().process_frame
	if measure!=null:
		boot_stage(measure,"config_begin")
		measure.times = {}
		measure.clock = Time.get_ticks_usec()
		measure.elapsed = 0
		measure.group = 0
		status.measure = measure
	# Chạy cùng lúc với bước đọc cấu hình, nên gói đã có trong máy không làm vào game lâu hơn. Đang dùng bản dự phòng thì
	# mạng hoặc nguồn có vấn đề, không chờ thêm.
	if commit:
		fetch_kit(kit)
	else:
		kit = {"packs":{}}
	var data:Dictionary = await candidate.load_set(store.path(doc.packs.world),store.path(Catalog.pack(doc,"actors")),status)
	if data.is_empty() and plain_pack(doc,"actors","pack") and await ensure(doc.packs.actors):
		candidate = Loader.new()
		data = await candidate.load_set(store.path(doc.packs.world),store.path(doc.packs.actors),status)
	if measure!=null:
		measure.times[measure.group] = measure.elapsed+Time.get_ticks_usec()-measure.clock
		measure.decode = 0
		for duration in measure.times.values():
			measure.decode += int(duration)
		measure.decode = floori(measure.decode/1000.0)
	if data.is_empty() or (commit and not store.activate(doc)):
		return false
	data.visuals.kit = await take_kit(kit,0 if kit.get("stalled",false) else kit_patience_ms)
	retire_index()
	active = doc
	assets = data
	loader = candidate
	status = {"phase":"ready","version":doc.version,"reason":""}
	return true

func outfit() -> Dictionary:
	if busy or active.is_empty() or not active.packs.has("outfit"):
		return {}
	busy = true
	var result := {}
	if await ensure(Catalog.pack(active,"outfit")):
		result = loader.animations(store.path(Catalog.pack(active,"outfit")),false)
	if not result and plain_pack(active,"outfit","pack") and await ensure(active.packs.outfit):
		result = loader.animations(store.path(active.packs.outfit),false)
	busy = false
	return result

# Record transitions at the source. A cached track may be ready before
# the next frame samples the loading panel.
static func region_stage(progress:Dictionary,stage:String):
	progress.stage = stage
	if progress.has("measure"):
		if not progress.measure.has("region_stages"):
			progress.measure.region_stages = []
		progress.measure.region_stages.append([stage,Time.get_ticks_msec()])

# Only the foreground map owns music and a visible loading screen.
func prepare_region(id:int,progress:Dictionary):
	if not progress.has("actors"):
		return
	region_stage(progress,"initialize")
	await get_tree().process_frame
	if not progress.has("track"):
		region_stage(progress,"music")
		progress.music = {}
		progress.track = await soundtrack(id,progress.get("measure"),progress.music)
	region_stage(progress,"components")
	await get_tree().process_frame

# Mã map -> mục "layers" trong regions/<map>.json. Map không có gói lớp thì vắng.
var region_layers := {}

# Tải gói của một map vào máy mà không mở: không đụng map đang chơi, không giải nén, không giữ gì trong bộ nhớ.
# Người gọi đặt progress.stop thì dừng sau gói đang tải.
func stock_region(id:int,progress:Dictionary) -> Dictionary:
	const Region = preload("region.gd")
	var result := await fetch(settings.origin+"regions/%d.json"%id,4096,"",progress)
	var doc = JSON.parse_string(result[0].get_string_from_utf8()) if result else null
	if not Region.valid(doc,id):
		return {}
	var items := [doc.grid,doc.images]
	var track = await music_entry(str(id),progress)
	if track!=null:
		items.append(track)
	for item in items:
		if progress.has("stop") or not await ensure(item,progress):
			return {}
	return {"id":id}

# progress.ahead: chỉ tải trước, xem stock_region().
func load_region(id:int,definition:Dictionary,progress:Dictionary) -> Dictionary:
	const Region = preload("region.gd")
	if progress.has("ahead"):
		return {} if active.is_empty() else await stock_region(id,progress)
	if busy or active.is_empty() or definition.is_empty():
		return {}
	const MapRetry = preload("map_retry.gd")
	busy = true
	progress.erase("map_error")
	progress.erase("response_code")
	var clock := 0
	var result := await fetch(settings.origin+"regions/%d.json"%id,4096,"",progress)
	var data := {}
	if not result.is_empty():
		var doc = JSON.parse_string(result[0].get_string_from_utf8())
		if Region.valid(doc,id):
			if doc.has("layers"):
				region_layers[id] = doc.layers
			else:
				region_layers.erase(id)
			progress.total = int(doc.grid.size)+int(doc.images.size)
			var count := int(definition.HorizontalCount)*int(definition.VerticalCount)
			for attempt in range(1,MAX_RETRIES+2):
				if attempt>1:
					await get_tree().create_timer(RETRY_DELAY).timeout
				progress.erase("retry_message")
				progress.done = 0
				progress.erase("stage")
				if not await ensure(doc.grid,progress):
					if not MapRetry.retry(progress,id,attempt,MAX_RETRIES):
						break
					continue
				progress.done = int(doc.grid.size)
				if not await ensure(doc.images,progress):
					if not MapRetry.retry(progress,id,attempt,MAX_RETRIES):
						break
					continue
				progress.done = progress.total
				if progress.has("actors") and progress.get("response_code")==200:
					region_stage(progress,"unpack")
					await get_tree().process_frame
				await prepare_region(id,progress)
				if progress.has("measure"):
					clock = Time.get_ticks_msec()
				data = Region.unpack(doc,store.path(doc.grid))
				var loaded:bool = not data.is_empty() and loader.switch_images(store.path(doc.images),count)
				if progress.has("measure"):
					progress.measure.decode = progress.measure.get("decode",0)+Time.get_ticks_msec()-clock
				if loaded:
					break
				var broken:Dictionary = doc.images if data else doc.grid
				data.clear()
				DirAccess.remove_absolute(store.path(broken))
				if not MapRetry.retry(progress,id,attempt,MAX_RETRIES,true):
					break
	busy = false
	return data

const Lifetime = preload("lifetime.gd")
var actors := {"gate":Lifetime.new(),"index":{}}

var packages := preload("scene_packages.gd").new()

# Only declared scene assets participate. A missing optional stand entry
# resolves to {} in UnitAnimation.body and never starts a download.
func scene_pack(batch:Dictionary,item:Dictionary) -> bool:
	if batch.gate.retired:
		return false
	if not animations.deferred:
		return await ensure(item)
	var key := "%s/%d/%s"%[item.sha256,int(item.size),item.url]
	if packages.active.has(key):
		return await packages.active[key].finished
	var job := packages.start(key)
	while not batch.gate.retired:
		var ready := await ensure(item,{"scope":batch.gate})
		if batch.gate.retired:
			break
		if ready:
			packages.finish(job,true)
			return true
		if item.has("profile"):
			break
		packages.pause(job)
		if not await job.retry:
			break
	packages.finish(job,false)
	return false

func retire_index():
	actors.gate.request(Lifetime.Mode.DESTROY)
	packages.cancel()
	if actors.gate.take()==Lifetime.Mode.DESTROY:
		actors.index.clear()
	actors = {"gate":Lifetime.new(),"index":{}}

const UnitAnimation = preload("unit_animation.gd")
var animations = preload("actor_animation.gd").new()

func animation_ready(batch:Dictionary) -> bool:
	if animations.deferred and not batch.gate.retired:
		await get_tree().process_frame
	return not batch.gate.retired

func unit_clip(resource:String,direction:int,motion:String) -> Dictionary:
	var batch := actors
	batch.gate.begin()
	var clip := await read_clip(batch,resource,direction,motion)
	if clip and not batch.gate.retired:
		clip.sound = await unit_audio(batch,resource,motion)
	batch.gate.finish()
	if batch.gate.take()==Lifetime.Mode.DESTROY:
		batch.index.clear()
	return {} if batch.gate.retired else clip

func read_clip(batch:Dictionary,resource:String,direction:int,motion:String) -> Dictionary:
	motion = UnitAnimation.motion(motion)
	if resource.is_empty() or motion.is_empty():
		return {}
	return await profiled_sheet(batch,motion,resource,"Body",direction)

var previews := {}

func preview(id:int,measure=null) -> Texture2D:
	const Region = preload("region.gd")
	var transfer := {"measure":measure} if measure!=null else {}
	if previews.is_empty():
		var response := await fetch(settings.origin+"regions/previews.json",131072,"",transfer)
		if response.is_empty():
			return null
		var catalog = JSON.parse_string(response[0].get_string_from_utf8())
		if not catalog is Dictionary:
			return null
		previews = catalog
	var entry = previews.get(str(id))
	if not Region.item(entry) or not await ensure(entry,transfer):
		return null
	var clock := Time.get_ticks_msec() if measure!=null else 0
	var archive := ZIPReader.new()
	if Buffers.open(archive,store.path(entry))!=OK:
		return null
	var texture = loader.texture(archive,"preview")
	archive.close()
	if measure!=null:
		measure.decode = measure.get("decode",0)+Time.get_ticks_msec()-clock
	return texture

func world_pack() -> Dictionary:
	const Region = preload("region.gd")
	var data := await fetch(settings.origin+"regions/atlas.json",4096)
	if data.is_empty():
		return {}
	var pack = JSON.parse_string(data[0].get_string_from_utf8())
	if not Region.item(pack) or not await ensure(pack):
		return {}
	return pack

func world_art(pack:Dictionary) -> Dictionary:
	var zip := ZIPReader.new()
	if Buffers.open(zip,store.path(pack))!=OK:
		return {}
	var result := {}
	for item in zip.get_files():
		if item.ends_with(".png"):
			var key := item.trim_suffix(".png")
			result[key] = loader.texture(zip,key)
	zip.close()
	return result

func layers(request:Dictionary) -> Dictionary:
	var batch := actors
	batch.gate.begin()
	var result := await read_layers(batch,request)
	batch.gate.finish()
	if batch.gate.take()==Lifetime.Mode.DESTROY:
		batch.index.clear()
	return {} if batch.gate.retired else result

class IndexLoad extends RefCounted:
	signal finished

# One request per index and scene. A failed request wakes its waiters
# without caching a failure or triggering one retry per actor.
func layer_index(batch:Dictionary,name:String,unit:=false) -> Dictionary:
	if batch.gate.retired:
		return {}
	if batch.index.has(name):
		return batch.index[name]
	if not batch.has("loading"):
		batch.loading = {}
	if batch.loading.has(name):
		await batch.loading[name].finished
		return {} if batch.gate.retired else batch.index.get(name,{})
	var request := IndexLoad.new()
	batch.loading[name] = request
	var path := name
	if unit:
		path = ("units-"+name).replace("units-normalstand1","units")
	var limit := 524288 if name=="voices" else (1048576 if unit else 2097152)
	var response := await fetch(settings.origin+"regions/"+path+".json",limit)
	if response and not batch.gate.retired:
		var index = JSON.parse_string(response[0].get_string_from_utf8())
		if index is Dictionary:
			if unit and not (index.get("keys") is Dictionary and index.get("clips") is Dictionary):
				index = null
			elif name=="voices" and not (index.get("actors") is Dictionary and index.get("clips") is Dictionary):
				index = null
			if index!=null:
				batch.index[name] = index
	batch.loading.erase(name)
	request.finished.emit()
	return {} if batch.gate.retired else batch.index.get(name,{})

static func layer_folder(sex:String,key:String,id:String) -> String:
	return ("Rider/" if key=="Rider" else sex+"/"+("Helm" if key=="Head" else key)+"/")+id

# Loại hình của lần mở game này, chung cho nhân vật, quái, kỹ năng và hiệu ứng: "" là PNG, null là chưa chọn (KiemTheMobile#361).
var texture_profile = null

func choose_profile(textures) -> String:
	if texture_profile==null:
		var version = textures.get(Loader.ASTC) if textures is Dictionary else null
		var reason := ""
		if not Loader.integer(version) or version!=Loader.ASTC_VERSION:
			reason = "catalog"
		elif not loader.keeps_astc():
			reason = "gpu"
		texture_profile = "" if reason else Loader.ASTC
		print("TEXTURES ",texture_profile if texture_profile else "png"," reason=",reason if reason else "ok"," gpu=",RenderingServer.get_video_adapter_name())
	return texture_profile

# Gói của một phần trang phục: null khi bộ đồ không có, {} khi không đọc được danh mục. Gói ASTC mang thêm khóa profile. Danh mục ASTC
# thiếu gói, hoặc gói đó đã hỏng, thì trả gói PNG cùng khóa.
func layer_item(batch:Dictionary,action:String,folder:String,direction:int,profile:String):
	if profile:
		var name := "layers-"+action+"."+profile
		var packed := await layer_index(batch,name)
		if batch.gate.retired:
			return null
		if not batch.index.has(name):
			batch.index[name] = {}
			print("TEXTURE_FALLBACK ",name," reason=index")
		var row = packed.get(folder)
		var item = row.get(str(direction)) if row is Dictionary else null
		if preload("region.gd").item(item) and not batch.get("rejected",{}).has(item.sha256):
			return item.merged({"profile":profile})
	var index := await layer_index(batch,"layers-"+action)
	if not index:
		return {}
	var group = index.get(folder)
	return group.get(str(direction)) if group is Dictionary else null

# Hình của một gói, {} khi không tải hoặc không đọc được. started giữ kết quả các gói đã tải song song.
# Giữ 48 gói dùng gần nhất. Gói cũ hơn chỉ còn tham chiếu yếu: dáng nào đang vẽ hình đó thì lần hỏi sau nhận lại đúng hình,
# không đọc lại gói (KiemTheMobile#364); không ai vẽ nữa thì hình tự được trả.
func layer_part(batch:Dictionary,item:Dictionary,started:Dictionary) -> Dictionary:
	if not batch.has("components"):
		batch.components = {}
	var loaded:Dictionary = batch.components
	var older:Dictionary = batch.get_or_add("older",{})
	if older.has(item.sha256):
		var image = older[item.sha256].get_ref()
		older.erase(item.sha256)
		if image:
			make_room(batch)
			loaded[item.sha256] = {"frames":image.get_meta("frames"),"image":image}
	if not loaded.has(item.sha256):
		var ready:bool = started[item.sha256] if started.has(item.sha256) else await scene_pack(batch,item)
		if not ready or not await animation_ready(batch):
			return {}
		if loaded.has(item.sha256):
			return loaded[item.sha256]
		var part := loader.component(store.path(item))
		if not part:
			return {}
		make_room(batch)
		loaded[item.sha256] = part
	var found:Dictionary = loaded[item.sha256]
	loaded.erase(item.sha256)
	loaded[item.sha256] = found
	return found

static func make_room(batch:Dictionary):
	var loaded:Dictionary = batch.components
	var older:Dictionary = batch.older
	if loaded.size()<48:
		return
	# Dọn tham chiếu đã chết mỗi khi bảng dài gấp đôi lần dọn trước, không quét cả bảng ở từng gói.
	if older.size()>=batch.get("sweep_at",256):
		for key in older.keys():
			if not older[key].get_ref():
				older.erase(key)
		batch.sweep_at = maxi(256,older.size()*2)
	var oldest:String = loaded.keys()[0]
	var part:Dictionary = loaded[oldest]
	loaded.erase(oldest)
	if part.get("image") is Texture2D:
		part.image.set_meta("frames",part.frames)
		older[oldest] = weakref(part.image)

func start_pack(batch:Dictionary,item:Dictionary,done:Dictionary):
	done[item.sha256] = await scene_pack(batch,item)

func read_layers(batch:Dictionary,request:Dictionary) -> Dictionary:
	const Region = preload("region.gd")
	var catalog := await layer_index(batch,"layers")
	if not catalog.get("actions") is Dictionary or not catalog.get("order") is Dictionary:
		return {}
	var riding:bool = request.skin.get("IsRiding",not request.skin.Rider.is_empty())
	var action:String = animations.action(catalog.actions,request.skin.Weapon,request.action,riding)
	if not action:
		return {}
	var sex:String = request.sex
	var order = catalog.order.get(sex)
	if not order is Dictionary or not order.get("DEFAULT") is Dictionary:
		return {}
	var profile := choose_profile(catalog.get("textures"))
	var items := {}
	for key in ["Armor","Head","Weapon","Mantle","Rider"]:
		var id:String = request.skin[key]
		if id.is_empty() or (key=="Rider" and not riding):
			continue
		var item = await layer_item(batch,action,layer_folder(sex,key,id),request.direction,profile)
		if item==null and key!="Armor":
			continue
		if not Region.item(item) or batch.gate.retired:
			return {}
		items[key] = item
	var result := {"order":order,"action":action,"parts":{}}
	var started := {}
	if animations.deferred:
		# Start every part at once. The loop below joins these jobs (#245).
		for item in items.values():
			if not started.has(item.sha256) and not batch.get("components",{}).has(item.sha256) and not FileAccess.file_exists(store.path(item)):
				start_pack(batch,item,started)
	for key in items:
		var item:Dictionary = items[key]
		var part := await layer_part(batch,item,started)
		if not part and item.has("profile") and not batch.gate.retired:
			batch.get_or_add("rejected",{})[item.sha256] = true
			print("TEXTURE_FALLBACK ",item.url," reason=pack")
			item = await layer_item(batch,action,layer_folder(sex,key,request.skin[key]),request.direction,"")
			part = await layer_part(batch,item,{}) if Region.item(item) else {}
		if not part:
			return {}
		result.parts[key] = part
	return result

var music_index := {}
var music_digest := ""
var music_clip:AudioStreamWAV

func soundtrack(id:int,measure=null,transfer:={}) -> AudioStreamWAV:
	return await music_track(str(id),measure,transfer)

# Mục của bài nhạc trong regions/music.json, null khi không có.
func music_entry(key:String,transfer:Dictionary) -> Variant:
	if not music_index:
		var response := await fetch(settings.origin+"regions/music.json",524288,"",transfer)
		if not response:
			return null
		var index = JSON.parse_string(response[0].get_string_from_utf8())
		if not index is Dictionary:
			return null
		music_index = index
	var entry = music_index.get(key)
	return entry if preload("region.gd").item(entry) else null

# transfer nhận total khi bắt đầu tải gói nhạc, và số byte đã nhận như mọi lần tải gói.
func music_track(key:String,measure=null,transfer:={}) -> AudioStreamWAV:
	if not settings.has("origin"):
		return null
	if measure!=null:
		transfer.measure = measure
	var entry = await music_entry(key,transfer)
	if entry==null:
		return null
	if key!="login" and music_digest==entry.sha256:
		if measure!=null:
			measure.hits = measure.get("hits",0)+1
		return music_clip
	transfer.total = int(entry.size)
	if not await ensure(entry,transfer):
		return null
	var clock := Time.get_ticks_msec() if measure!=null else 0
	var zip := ZIPReader.new()
	if Buffers.open(zip,store.path(entry))!=OK:
		return null
	var clip := preload("pcm.gd").stream(Buffers.read(zip,"music.wav"))
	zip.close()
	if measure!=null:
		measure.decode = measure.get("decode",0)+Time.get_ticks_msec()-clock
	if clip and clip.get_length()>0:
		if key=="login":
			return clip
		music_digest = entry.sha256
		music_clip = clip
		return clip
	return null

var voice_index := {}
var unit_sounds := {}

func unit_audio(batch:Dictionary,resource:String,motion:String):
	if resource.is_empty() or UnitAnimation.motion(motion).is_empty():
		return null
	if not voice_index:
		var data := await layer_index(batch,"voices")
		if data.is_empty() or batch.gate.retired:
			return null
		voice_index = data
	var item := UnitAnimation.sound(voice_index,resource,motion)
	return await read_sound(batch,item,true)

func read_sound(batch:Dictionary,item,actor:=false):
	if not preload("region.gd").item(item):
		return null
	if unit_sounds.has(item.sha256):
		return unit_sounds[item.sha256]
	if not await scene_pack(batch,item) or batch.gate.retired:
		return null
	if actor and not await animation_ready(batch):
		return null
	if unit_sounds.has(item.sha256):
		return unit_sounds[item.sha256]
	var zip := ZIPReader.new()
	if Buffers.open(zip,store.path(item))!=OK:
		return null
	var sound := preload("pcm.gd").stream(Buffers.read(zip,"cue.wav"))
	zip.close()
	if sound:
		unit_sounds[item.sha256] = sound
	return sound

const EffectAnimation = preload("effect_animation.gd")

static func spell_item(row:Dictionary,phase:String,direction:int) -> Dictionary:
	return EffectAnimation.item(row,phase,direction)

# A sheet owns only atlas data. Keep per-monster sounds, and per-skill
# companion phases, on each fresh playback returned by lookup().
func animation_sheet(batch:Dictionary,item:Dictionary) -> Dictionary:
	if not item or batch.gate.retired:
		return {}
	if not batch.has("sheets"):
		batch.sheets = EffectAnimation.new()
	var ready:Dictionary = batch.sheets.lookup(item.sha256)
	if ready:
		return ready
	if not await scene_pack(batch,item) or not await animation_ready(batch):
		return {}
	# A simultaneous request may have finished while this archive downloaded.
	ready = batch.sheets.lookup(item.sha256)
	if ready:
		return ready
	return batch.sheets.remember(item.sha256,loader.unit_clip(store.path(item)))

# Chỉ mục quái, kỹ năng, hiệu ứng theo loại hình của lần mở game này: bản ASTC khi có, không thì bản PNG.
func sheet_index(batch:Dictionary,name:String,unit:=false) -> Dictionary:
	if texture_profile==null:
		# Chưa tải được layers.json thì chưa chọn loại hình, để lần sau còn chọn lại.
		var catalog := await layer_index(batch,"layers")
		if catalog:
			choose_profile(catalog.get("textures"))
	var profile:String = texture_profile if texture_profile else ""
	if profile and not batch.gate.retired:
		var other := name+"."+profile
		var packed := await layer_index(batch,other,unit)
		if packed or batch.gate.retired:
			return packed
		if not batch.index.has(other):
			batch.index[other] = {}
			print("TEXTURE_FALLBACK ",other," reason=index")
	return await layer_index(batch,name,unit)

# Gói của một quái ("Body"), một hiệu ứng ("Aura") hay một phần của kỹ năng trong chỉ mục, {} khi không có.
static func sheet_item(index:Dictionary,key:String,phase:String,direction:int) -> Dictionary:
	if phase=="Body":
		return UnitAnimation.body(index,key,direction) if index else {}
	var row = index.get(key)
	if phase=="Aura":
		return row.item if EffectAnimation.aura(row) else {}
	return spell_item(row,phase,direction) if row is Dictionary else {}

# Gói ASTC hỏng hoặc thiếu thì đúng gói đó dùng PNG.
func profiled_sheet(batch:Dictionary,name:String,key:String,phase:String,direction:int) -> Dictionary:
	var unit := phase=="Body"
	var index := await sheet_index(batch,name,unit)
	var item := sheet_item(index,key,phase,direction)
	if item and not batch.get("rejected",{}).has(item.sha256):
		var sheet := await animation_sheet(batch,item)
		if sheet or batch.gate.retired:
			return sheet
	if not texture_profile:
		return {}
	var plain := await layer_index(batch,name,unit)
	if batch.gate.retired or is_same(plain,index):
		return {}
	if item and not batch.get("rejected",{}).has(item.sha256):
		batch.get_or_add("rejected",{})[item.sha256] = true
		print("TEXTURE_FALLBACK ",item.url," reason=pack")
	return await animation_sheet(batch,sheet_item(plain,key,phase,direction))

func spell_voice(batch:Dictionary,index:Dictionary,id:int,phase:String,clip:Dictionary):
	var name := EffectAnimation.cue(index,id,phase)
	if not name or batch.gate.retired:
		return
	var sound = await read_sound(batch,index.clips[name],true)
	if clip and sound:
		clip.name = name
		clip.sound = sound

func spell_clip(id:int,phase:String,direction:int) -> Dictionary:
	if phase=="Aura":
		return await aura_clip(id)
	var batch := actors
	batch.gate.begin()
	var result := {}
	var index := await sheet_index(batch,"spells")
	var row = index.get(str(id))
	if row is Dictionary:
		result = await profiled_sheet(batch,"spells",str(id),phase,direction)
		if result:
			result.action = row
			var sounds := await layer_index(batch,"spell-audio")
			await spell_voice(batch,sounds,id,phase,result)
			var other := EffectAnimation.companion(phase)
			if other and not batch.gate.retired:
				var extra := await profiled_sheet(batch,"spells",str(id),other,direction)
				await spell_voice(batch,sounds,id,other,extra)
				if extra:
					extra.action = row
					result.companion = {"phase":other,"clip":extra}
	batch.gate.finish()
	if batch.gate.take()==Lifetime.Mode.DESTROY:
		batch.index.clear()
	return {} if batch.gate.retired else result

var lows := {}                                               # SHA gói -> mép dưới nhìn thấy, mỗi hình trên đầu chỉ đọc một lần

func aura_clip(id:int) -> Dictionary:
	var batch := actors
	batch.gate.begin()
	var result := {}
	var index := await sheet_index(batch,"auras")
	var row = index.get(str(id))
	if EffectAnimation.aura(row):
		result = await profiled_sheet(batch,"auras",str(id),"Aura",0)
		if result:
			result.loop = row.Loop
			result.ground = row.PosType=="ground"
			result.head = row.PosType=="head"
			if result.head:
				var digest:String = result.sheet.digest
				if not lows.has(digest):
					lows[digest] = await preload("visible_low.gd").measure(store.path({"sha256":digest}),result.frames)
				if lows[digest]!=null:
					result.low = lows[digest]
	batch.gate.finish()
	if batch.gate.take()==Lifetime.Mode.DESTROY:
		batch.index.clear()
	return {} if batch.gate.retired else result

func cast_sound(name:String) -> Dictionary:
	var batch := actors
	batch.gate.begin()
	var index := await layer_index(batch,"cast-audio")
	var sound = await read_sound(batch,index.get(name))
	batch.gate.finish()
	if batch.gate.take()==Lifetime.Mode.DESTROY:
		batch.index.clear()
	return {} if batch.gate.retired or not sound else {"name":name,"sound":sound}
