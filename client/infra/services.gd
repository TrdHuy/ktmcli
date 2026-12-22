extends Node
var content = preload("res://infra/content/updater.gd").new()
var connection = preload("res://infra/network/session.gd").new()
var perf = connection.driver.perf
var recorder = preload("res://infra/content/voice_recorder.gd").new()
var voice_service = preload("res://infra/network/driver/voice_service.gd").new()
var voice = preload("res://infra/content/voice.gd").new()
var units = preload("res://infra/content/unit_players.gd").new()
var magic = preload("res://infra/content/spell_players.gd").new()
var click := AudioStreamPlayer.new()
var music := preload("res://infra/content/music.gd").new()
var accounts := preload("res://infra/platform/saved_account.gd").new()
const AdminCommands = preload("res://infra/platform/admin_commands.gd")
var gm_help = null
var trial = preload("res://infra/platform/trial.gd").new()

var maps := {}
# The map whose images the loader has open, 0 before the first one.
var loaded_map := 0
var local_preview:Texture2D
var pending := {}
var loading := {}

var frames = preload("res://infra/platform/frame_rate.gd").new()
var responses := -1
var charge := -1

func _ready():
	connection.driver.device = preload("res://infra/platform/device_id.gd").current()
	add_child(units)
	add_child(magic)
	add_child(voice)
	add_child(recorder)
	add_child(voice_service)
	click.max_polyphony = 8
	add_child(click)
	add_child(music)
	add_child(content)
	add_child(connection)

# The configured origin with a trailing "/", or empty when it is invalid.
func origin() -> String:
	const Endpoint = preload("res://infra/network/driver/endpoint.gd")
	return Endpoint.parse(Endpoint.origin()).get("base","")

# The driver keeps the form values of an accepted sign-in until this poll.
func remember_login():
	var login:Array = connection.driver.take_login()
	if login:
		accounts.accepted(login[0],login[1])

func voice_session(active:bool):
	recorder.release()
	var settings:Dictionary = connection.driver.settings if active and not connection.spectating else {}
	voice_service.configure_session(settings)

func start_voice() -> bool:
	if connection.spectating:
		return false
	if OS.has_feature("android") and not "android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
		OS.request_permission("RECORD_AUDIO")
		return false
	return recorder.record()

func exchange_voice(action:Dictionary) -> String:
	if connection.spectating or connection.phase!="playing" or action.get("op") not in ["voice_send","voice_download"]:
		return ""
	var driver = connection.driver
	var role:int = driver.role_id
	var zone:int = driver.character.get(37,0)
	var result:Dictionary
	if action.op=="voice_send":
		result = await voice_service.upload(role,zone,driver.role_name,
			action.to,action.channel,recorder.result_data.duplicate())
	else:
		result = await voice_service.download(action.id)
	if connection.phase!="playing" or result.is_empty() or driver!=connection.driver:
		return ""
	if role!=driver.role_id or zone!=driver.character.get(37,0):
		return ""
	if result.has("chat") and not driver.send_chat(result.chat):
		return "Không thể gửi tin nhắn thoại."
	if result.has("audio") and not recorder.recording and recorder.result_data.is_empty():
		recorder.play(result.audio)
	return result.get("notice","")

var intro := preload("res://infra/content/first_screen.gd").new()

func first_screen(version:int) -> Dictionary:
	return intro.cached(content.store,version)

func start_update(config:Dictionary):
	if not perf.enabled:
		content.start(config,null,true)
		return
	if not perf.active:
		perf.begin("startup")
	perf.mark("manifest_check")
	var id:int = perf.active
	var measure := {}
	await content.start(config,measure,true)
	if id==perf.active:
		perf.prepared_boot(id,measure)
		perf.resources(measure)
		if content.status.phase=="cancelled":
			perf.finish("update_cancelled")
		elif content.status.phase=="error":
			perf.finish("update_error")
		else:
			if OS.has_feature("web") and content.status.phase=="ready":
				perf.mark("browser_storage_flushed")
			perf.mark("config_ready")

func answer_update(accepted:bool) -> bool:
	return content.answer_update(accepted)

func get_update_status() -> Dictionary:
	return content.download_status()

func take_assets() -> Dictionary:
	var result:Dictionary = content.assets
	voice.bind(result.get("sounds",{}))
	click.stream = voice.clips.get("click")
	connection.bind_titles(result.tables.titles)
	connection.bind_dialog_items(result.items)
	maps = result.tables.maps.duplicate(true)
	content.assets = {}
	return result

func item_rolls(rows:Array) -> Dictionary:
	var result := {}
	var valid := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	for row in rows:
		var value = row.get(8)
		if not value is String or value.is_empty() or value.length()%4 or not row.has(1):
			continue
		if not valid.search(value):
			continue
		var raw := Marshalls.base64_to_raw(value)
		if raw.size():
			var rolls = preload("res://infra/network/driver/proto.gd").decode("item_gen_byte_data",raw)
			if rolls!=null:
				result[row[1]] = rolls
	return result

var offline_maps = preload("res://infra/content/offline_maps.gd").new()

func bonus_listing(maps:Dictionary) -> Dictionary:
	return await offline_maps.listing(content,maps)

func download_bonus_map(id:int,progress:Dictionary) -> String:
	return await offline_maps.download(content,id,progress)

func clear_bonus():
	offline_maps.clear()

func login_art() -> Dictionary:
	return intro.controls(content.store,content.active.get("packs",{}).get("intro",{}))

func welcome_art() -> Dictionary:
	var pack:Dictionary = content.active.get("packs",{}).get("intro",{})
	return content.loader.welcome_art(content.store.path(pack)) if pack else {}

var sprite_bundles := preload("res://infra/content/sprite_bundles.gd").new()
var roster_key := ""
var world_key := ""

func release_roster():
	if roster_key:
		sprite_bundles.release(roster_key)
		roster_key = ""
		set_process(true)

func _process(_delta:float):
	sprite_bundles.collect()
	if sprite_bundles.bundles.size()<=int(not roster_key.is_empty())+int(not world_key.is_empty()):
		set_process(false)

func roster_art(animation:bool=true) -> Dictionary:
	var pack:Dictionary = content.active.get("packs",{}).get("intro",{})
	if not pack:
		release_roster()
		return {}
	var path:String = content.store.path(pack)
	if roster_key!=path:
		release_roster()
	# Cache UI sprites only. Large animation sheets still belong to the picker.
	var skins := sprite_bundles.atlas(path,"role_intro")
	var art:Dictionary = content.loader.roster_art(path,animation,skins)
	if not roster_key and art.get("skins"):
		sprite_bundles.acquire(path,{"role_intro":art.skins})
		roster_key = path
	return art

# Region loading binds the next archive before gameplay accepts the spawn.
# During that gap old draws must neither read nor evict the new tile set.
func world_tiles(id:int,ids:Array,phase:String,slots:Array=[],margin:Array=[]) -> Dictionary:
	if loading or not loaded_map or id!=loaded_map or phase in ["loading_region","resource_error"]:
		return {}
	var loader = content.loader
	var cache = loader.map_tiles
	if phase=="playing" and slots:
		cache.focus(slots)
		cache.prefetch(loader.terrain)
	var images := tiles(ids,margin if phase=="playing" else [])
	if cache.failed and phase=="playing":
		connection.driver.drop()
		connection.driver.failure = tile_error(id,cache.failed)
		connection.resources_failed()
		loader.clear_tiles()
		return {}
	return images

static func tile_error(id:int,layer:int) -> String:
	return "Không thể đọc ảnh %d của bản đồ %d. Hãy kiểm tra gói tài nguyên."%[layer,id]

func prepare_tile(id:int,onscreen:bool) -> bool:
	return await content.loader.prepare_tile(id,onscreen)

func tiles(ids:Array,margin:Array=[]) -> Dictionary:
	return content.loader.tiles(ids,margin)

func request_outfit() -> Dictionary:
	return await content.outfit()

func margin(width:float) -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	return maxf(safe.position.x,screen.x-safe.end.x)*width/screen.x if safe.size.x>0 else 0.0

func toggle_trial():
	if trial.actors:
		trial.actors = 0
	else:
		trial.begin(1)

func sample():
	trial.frame()

func stats() -> Dictionary:
	return {"actors":trial.actors,"window":trial.window}

func report_frame():
	if OS.get_name()=="iOS":
		var marker := FileAccess.open("user://scene-ready.txt",FileAccess.WRITE)
		if marker:
			marker.store_string("VILLAGE_READY")
			marker.close()
	print("VILLAGE_READY ms=",Time.get_ticks_msec())

func trace_portals() -> bool:
	if not OS.is_debug_build():
		return false
	if OS.has_feature("web"):
		return "ktmRenderTrace=119" in browser_query().trim_prefix("?").split("&")
	if Engine.has_singleton("AndroidRuntime"):
		var activity = Engine.get_singleton("AndroidRuntime").getActivity()
		if activity!=null:
			var intent = activity.getIntent()
			return intent!=null and intent.getBooleanExtra("ktmRenderTrace119",false)
	return false

# Chế độ khán giả: trang host đặt window.watchRoute và window.watchTicket.
# Vé chỉ đi tiếp vào giao thức con của WebSocket, không ghi log.
func watch_request() -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var bridge = Engine.get_singleton("JavaScriptBridge")
	var page = bridge.get_interface("window") if bridge else null
	if not page or not page.watchRoute is String or page.watchRoute.is_empty():
		return {}
	var ticket = page.watchTicket
	return {"route":page.watchRoute,"ticket":ticket if ticket is String else null}

func browser_query() -> String:
	if OS.has_feature("web"):
		var browser = Engine.get_singleton("JavaScriptBridge")
		if browser:
			return browser.get_interface("window").location.search
	return ""

func session(watch:=0) -> Dictionary:
	remember_login()
	if connection.take_switch():
		perform("reconnect",{})
	connection.driver.population.watch = watch
	frames.record(Engine.get_process_frames(),Time.get_ticks_usec()/1000000.0)
	var data:Dictionary = connection.snapshot()
	if data.phase=="authenticating":
		data.login_wait = connection.driver.login_wait
	if data.phase!="playing":
		if data.phase!="loading_region" and content.packages.active:
			content.retire_index()
		responses = -1
	elif responses!=data.responses or data.ping==9999:
		responses = data.responses
		charge = frames.battery()
	data.charge = charge
	data.rate = frames.fps
	if data.get("gm_auth",0)==1:
		if gm_help==null:
			gm_help = AdminCommands.rows()
		data.gm_help = gm_help
	if data.transfer:
		load_pending()
	if data.phase in ["entering","loading_region"]:
		data.loading = loading_status() if data.phase=="loading_region" else {}
	return data

func loading_status() -> Dictionary:
	if loading.is_empty():
		return {}
	if loading.has("stage"):
		var stage:String = loading.stage
		if stage=="components" and loading.has("tile_percent"):
			return {"name":loading.name,"actors":false,"percent":loading.tile_percent,"message":"Đang đọc dữ liệu thành phần bản đồ"}
		var status := {"name":loading.name,"actors":loading.actors,"stage":stage}
		if stage=="components" and not loading.has("parts") and connection.pending_map()>0:
			status.region = maps.get(str(connection.pending_map()),{})
			status.spawn = connection.driver.spawn
		return status
	var received:int = loading.done+loading.get("waiting_bytes",0)
	if loading.has("request"):
		received += loading.request.get_downloaded_bytes()
	var status := {"name":loading.name,"actors":loading.actors,"percent":clampi(floori(100.0*received/maxi(1,loading.total)),0,100)}
	if loading.has("retry_message"):
		status.message = loading.retry_message
		status.retry_title = loading.map_title
	return status

func reconnect(data:Dictionary) -> String:
	await perform("reconnect",data)
	return connection.phase

func scene_prompt() -> int:
	return content.packages.prompt()

func retry_scene_pack(serial:int):
	content.packages.answer(serial)

func take_version_warning() -> String:
	return connection.driver.release.take_warning()

func perform(op:String,data:Dictionary):
	if connection.spectating and op!="watch":
		return
	if op=="login":
		accounts.wanted = data.get("remember",false)
	if op in ["select","create","reconnect"]:
		connection.driver.release.configure(content.settings.get("app_version",0),content.active.get("version",""))
	if perf.enabled:
		match op:
			"login": perf.begin("login")
			"server": perf.begin("select_server")
			"select","create","reconnect": perf.ensure_enter()
	await connection.perform(op,data)
	remember_login()
	if perf.active and op in ["login","server","select","create","reconnect"]:
		match connection.phase:
			"servers": perf.finish("server_select_ui")
			"roster","creation": perf.finish("role_list_ready")
			"guest","role_error","lost","disconnected": perf.finish("failed")
	if op not in ["select","create","reconnect"]:
		return
	await load_pending()

func queue_tiles(plan:Dictionary):
	if loading.get("stage")=="components" and not loading.has("parts"):
		loading.parts = plan

func interrupted(id:int,flow:int) -> bool:
	if connection.pending_map()==id:
		return false
	if flow and flow==perf.active:
		perf.finish("interrupted")
	loading = {}
	content.loader.clear_tiles()
	local_preview = null
	music.change(null)
	return true

func load_pending():
	var id:int = connection.pending_map()
	if id<=0:
		return
	while loading:
		await get_tree().process_frame
		if connection.pending_map()!=id:
			return
	perf.loading(id)
	content.retire_index()
	content.loader.clear_tiles()
	local_preview = null
	var flow:int = perf.active
	if not music.login:
		music.change(null)
	var definition:Dictionary = maps.get(str(id),{})
	loading = {"name":definition.get("Name",""),"done":0,"total":0,"actors":false}
	if flow:
		loading.measure = {}
	if definition.is_empty():
		perf.finish("resource_error")
		await connection.finish_region(false,false,"Không thể tải bản đồ ID = %d. Hãy thoát Game, thử lại hoặc liên hệ với hỗ trợ để được giúp đỡ!"%id,"Lỗi nghiêm trọng")
		loading = {}
		return
	while content.busy:
		await get_tree().process_frame
	if interrupted(id,flow):
		return
	perf.mark("map_resources")
	if id!=loaded_map:
		pending = await content.load_region(id,definition,loading)
		if pending.is_empty():
			if flow and flow==perf.active:
				perf.prepared(flow,loading.measure)
				perf.resources(loading.measure)
			if interrupted(id,flow):
				return
			perf.finish("resource_error")
			await connection.finish_region(false,loading.get("response_code")==404,
				loading.get("map_error",""),loading.get("map_title",""))
			loading = {}
			return
		loaded_map = id
	else:
		await content.prepare_region(id,loading)
	if interrupted(id,flow):
		return
	if flow:
		perf.prepared(flow,loading.measure)
	# A slot outside the map completes immediately. Each valid WebP is
	# checked before the cover closes, including those outside the camera.
	var plan:Dictionary = loading.get("parts",{})
	if plan:
		var cache = content.loader.map_tiles
		cache.focus(plan.slots)
		var total:int = plan.slots.size()
		var done:int = total-cache.pending.size()
		if done:
			loading.tile_percent = cache.percent(done,total)
			await get_tree().process_frame
			if interrupted(id,flow):
				return
		var slice_start := Time.get_ticks_usec()
		while cache.pending:
			var layer:int = cache.pending.pop_front()
			var ready:bool = await prepare_tile(layer,plan.visible.has(layer))
			if interrupted(id,flow):
				return
			if not ready:
				content.loader.clear_tiles()
				perf.finish("resource_error")
				await connection.finish_region(false,false,tile_error(id,layer))
				loading = {}
				return
			done += 1
			loading.tile_percent = cache.percent(done,total)
			# Batch short local reads while leaving time for the cover to draw.
			if done==total or Time.get_ticks_usec()-slice_start>=3000:
				await get_tree().process_frame
				if interrupted(id,flow):
					return
				slice_start = Time.get_ticks_usec()
	if flow and flow==perf.active:
		perf.mark("minimap")
	loading.stage = "minimap"
	await get_tree().process_frame
	if interrupted(id,flow):
		return
	if definition.get("ShowMiniMap",false):
		local_preview = await content.preview(id,loading.get("measure"))
		if interrupted(id,flow):
			return
	if flow and flow==perf.active:
		perf.resources(loading.measure)
	music.change(loading.get("track"),true)
	if flow and flow==perf.active:
		perf.mark("map_2d_ready")
	loading.stage = "complete"
	await get_tree().create_timer(0.1).timeout
	if interrupted(id,flow):
		return
	loading.actors = true
	loading.done = maxi(1,loading.total)
	print("REGION_ASSETS_READY ",id)
	perf.mark("wait_server")
	if music.login:
		music.attach(loading.get("track"))
	await connection.finish_region(true)
	if flow and flow==perf.active:
		if connection.phase=="playing":
			perf.mark("scene_config_begin")
		else:
			perf.finish("enter_failed")
	loading = {}

func take_region() -> Dictionary:
	var data := pending
	pending = {}
	return data

func actor_clip(resource:String,direction:int,motion:String) -> Dictionary:
	return await content.unit_clip(resource,direction,motion)

func audio(state:Dictionary,muted:bool):
	voice.bind_actor(state.get("voice_owner",0))
	if muted:
		magic.clear()
	elif state.has("skill_sounds"):
		magic.play(state.skill_sounds,state.display[1],frames.fps)
	var audible:Dictionary = {} if muted else state.get("voices",{}).duplicate()
	if not muted:
		var statuses:Dictionary = state.get("role_status",{})
		for actor in state.get("players",[]):
			if actor.has("sound") and voice.clips.has(actor.sound):
				audible[actor.id] = {"action":actor.playback,"first":true,"clip":voice.clips[actor.sound],
					"serial":statuses.get(actor.id,{}).get("serial",0)}
				if actor.has("prefs"):
					audible[actor.id].volume = actor.prefs[1]
	units.sync(audible,state.display[1] if state.has("display") else 100)
	if state.has("display"):
		voice.volume_linear = clampf(state.display[1]/100.0,0.0,1.0)
	if muted:
		voice.advance("",0,"")
	elif not state.has("paused_model"):
		voice.advance(state.get("voice_pose",state.action),state.get("voice_cycle",floori(state.fraction)),state.cue)

func preview(id:int) -> Texture2D:
	if id==loaded_map and local_preview:
		return local_preview
	return await content.preview(id)

func world_pack() -> Dictionary:
	return await content.world_pack()

func release_world():
	if world_key:
		sprite_bundles.release(world_key)
		world_key = ""
		set_process(true)

# The map and its subpages share one verified atlas. Never cache the
# manifest itself or a partial decode, even if older art is still resident.
func world_art(pack:Dictionary) -> Dictionary:
	var key:String = "world/"+pack.sha256.to_lower() if pack else ""
	if key!=world_key:
		release_world()
	if not key:
		return {}
	var images := sprite_bundles.atlas(key,"world")
	if not images:
		images = content.world_art(pack)
		if not images or images.values().has(null):
			return images
	if not world_key and sprite_bundles.acquire(key,{"world":images}):
		world_key = key
	return images

func account_request(action:String,data:Dictionary) -> Dictionary:
	return await connection.account_request(action,data)

func layers(request:Dictionary) -> Dictionary:
	return await content.layers(request)

func play_click(level:int):
	if level>0 and click.stream:
		click.volume_linear = clampf(level/100.0,0,1)
		click.play()

func background(delta:float,level:int,phase:String):
	if phase=="playing" or (phase=="loading_region" and loading.get("stage")=="complete"):
		music.advance(delta,level)
	elif phase not in ["entering","loading_region"]:
		if content.loader.map_tiles.slots:
			content.loader.clear_tiles()
		local_preview = null
		if phase in ["guest","lost","authenticating","servers","roster","creation","loading_villages","creating","role_error"]:
			var request:int = music.begin_login()
			if request:
				var clip:AudioStreamWAV = await content.music_track("login")
				music.login_ready(request,clip)
				if OS.has_feature("qa_load_perf") and perf.enabled and music.login and music.playing:
					print("QA_LOGIN_MUSIC_STARTED")
		elif music.login or music.stream:
			music.change(null)

func spell_clip(job:Dictionary) -> Dictionary:
	if job.phase=="Cast":
		return await content.cast_sound(job.name)
	return await content.spell_clip(job.id,job.phase,job.direction)
