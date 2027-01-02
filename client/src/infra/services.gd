# Nối phiên, gói nội dung, loa và micro, và giữ thứ tự việc khi vào map. Bốn cửa của infra bọc lại phần này.
extends Node

const Network = preload("network/module.gd")
const Library = preload("content/module.gd")
const AdminCommands = preload("admin_commands.gd")
var gateway := Network.make()
var trace := gateway.trace()
var library := Library.make()
var speakers := Library.make_speakers()
var recorder := Library.make_recorder()
var accounts := preload("saved_account.gd").new()
var guides := preload("guide_progress.gd").new()
var signed_in := ""
var login_refusal := ""                                  # tài khoản đã nhớ mà không mở được mật khẩu
var trial = preload("trial.gd").new()
var gm_help = null

var maps := {}
# The map whose images the library has open, 0 before the first one.
var loaded_map := 0
var local_preview:Texture2D
var pending := {}
var player := 0                 # nhân vật ở khung gần nhất
var loading := {}

var frames = preload("frame_rate.gd").new()
var responses := -1
var charge := -1

func _ready():
	gateway.set_device(preload("device_id.gd").current())
	for part in [speakers,recorder,library,gateway]:
		add_child(part)

# The gateway keeps the form values of an accepted sign-in until this poll.
func remember_login():
	var login:Array = gateway.take_login()
	if login:
		signed_in = login[0]
		accounts.accepted(login[0],login[1])

# Máy chủ và nhân vật của lần chơi này, ghi vào dòng tài khoản vừa đăng nhập.
func note_play(op:String,data:Dictionary):
	var now := gateway.snapshot()
	if op=="server":
		for group in now.servers:
			for row in group.rows:
				if row.id==data.id:
					accounts.played(signed_in,{"server":row.name})
					return
	elif op=="create":
		# Chỉ ghi khi server đã nhận nhân vật mới.
		if now.phase in ["entering","loading_region","playing"]:
			accounts.played(signed_in,{"name":data.nickname,"level":1,"faction":0,"sex":data.sex})
	elif data.index in range(now.choices.size()):
		accounts.played(signed_in,now.choices[data.index])

func voice_session(active:bool):
	recorder.release()
	gateway.speech().open(active)

func start_voice() -> bool:
	if gateway.spectating():
		return false
	if OS.has_feature("android") and not "android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
		OS.request_permission("RECORD_AUDIO")
		return false
	return recorder.record()

func exchange_voice(action:Dictionary) -> String:
	var speech := gateway.speech()
	if action.op=="voice_send":
		return await speech.send(action.to,action.channel,recorder.result())
	var result := await speech.receive(action.id)
	if result.has("audio") and not recorder.recording() and recorder.result().is_empty():
		recorder.play(result.audio)
	return result.get("notice","")

func start_update(config:Dictionary):
	if not trace.enabled():
		library.start(config,null)
		return
	if not trace.journey():
		trace.begin("startup")
	trace.mark("manifest_check")
	var id := trace.journey()
	var measure := {}
	await library.start(config,measure)
	if id==trace.journey():
		trace.prepared_boot(id,measure)
		trace.resources(measure)
		var phase:String = library.status().phase
		if phase=="cancelled":
			trace.finish("update_cancelled")
		elif phase=="error":
			trace.finish("update_error")
		else:
			if OS.has_feature("web") and phase=="ready":
				trace.mark("browser_storage_flushed")
			trace.mark("config_ready")

func take_assets() -> Dictionary:
	var result := library.take()
	speakers.bind(result.get("sounds",{}),result.get("cues",{}))
	gateway.bind_names(result.tables.titles,result.items)
	# Cùng một bảng với game và ui, nên name_places() đổi tên một chỗ là mọi màn theo.
	maps = result.tables.maps
	return result

# Trong chuỗi tân thủ, tên nơi do server đặt thay tên bản đồ (KiemTheMobile#517). Đổi dòng trong bảng, giữ dòng gốc để trả lại khi ra khỏi chuỗi.
var places := []
var own_rows := {}

func name_places(dojo):
	var next:Array = dojo.places if dojo!=null and dojo.stage>0 else []
	if next==places or maps.is_empty():
		return
	# Vừa bái sư xong còn đứng lại một hai giây: giữ tên tới khi sang bản đồ khác.
	if next.is_empty() and dojo!=null and places.any(func(place): return int(place[0])==loaded_map):
		return
	maps.merge(own_rows,true)
	own_rows = {}
	places = next
	for place in places:
		var key := str(int(place[0]))
		if maps.has(key) and place[1] and not own_rows.has(key):
			own_rows[key] = maps[key]
			maps[key] = maps[key].merged({"Name":place[1],"ShowMiniMap":true},true)   # thôn bị cướp mượn bản đồ mê cung, vốn tắt bản đồ nhỏ

# Tải trước gói của các nơi đó, mỗi lúc một bản đồ, chỉ khi đang chơi và cảnh không chờ hình nào. Mỗi bản đồ thử một lần.
# Chuyển bản đồ thì thôi sau gói đang tải dở; đúng bản đồ đó thì lượt tải thường dùng chung gói ấy (updater.ensure).
var ahead := {}
var stocked := {}

func stock_places():
	if ahead or loading or gateway.spectating() or library.reading_scene():
		return
	for place in places:
		var id := int(place[0])
		if id!=loaded_map and not stocked.has(id) and maps.has(str(id)):
			stock(id)
			return

func stock(id:int):
	var job := {"ahead":true,"optional":true}
	ahead = job
	await library.load_region(id,maps[str(id)],job)
	if not job.has("stop"):
		stocked[id] = true
	ahead = {}

# The library keeps the tile window until clear_tiles(). Outside a map it is cleared once, so the
# frozen scene of a lost session is not decoded again every frame.
var windowed := false

func focus(slots:Array):
	windowed = not slots.is_empty()
	library.focus(slots)

func clear_tiles():
	windowed = false
	library.clear_tiles()

# Region loading binds the next archive before gameplay accepts the spawn.
# During that gap old draws must neither read nor evict the new tile set.
func world_tiles(id:int,ids:Array,phase:String,slots:Array=[],margin:Array=[]) -> Dictionary:
	if loading or not loaded_map or id!=loaded_map or phase in ["loading_region","resource_error"]:
		return {}
	if phase=="playing" and slots:
		focus(slots)
		library.prefetch()
	var images := library.tiles(ids,margin if phase=="playing" else [])
	var failed := library.failed_tile()
	if failed and phase=="playing":
		gateway.abandon_region(tile_error(id,failed))
		clear_tiles()
		return {}
	return images

static func tile_error(id:int,layer:int) -> String:
	return "Không thể đọc ảnh %d của bản đồ %d. Hãy kiểm tra gói tài nguyên."%[layer,id]

# Phần bề ngang mỗi bên phải chừa. Hỏi vùng an toàn là gọi sang hệ điều hành, mà hàm này chạy hai lần mỗi khung: hỏi lại mỗi giây
# hoặc khi đổi cỡ màn. ui/camera_hole.gd dùng cùng nhịp giây nên lề và lỗ camera đổi trong cùng một khung khi lật máy.
var edge := 0.0
var edge_asked := []

func margin(width:float) -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var screen := DisplayServer.screen_get_size()
	@warning_ignore("integer_division")
	var asking := [Time.get_ticks_msec()/1000,screen]
	if edge_asked!=asking:
		edge_asked = asking
		var safe := DisplayServer.get_display_safe_area()
		edge = 0.0 if safe.size.x<=0 or safe.size.x>=screen.x else inset(screen,safe,DisplayServer.get_display_cutouts())/screen.x
	return edge*width

# Khoảng chiều cao mà các cụm ở bốn góc HUD không chạm tới. Lỗ camera nằm trọn trong đó thì HUD sát mép, vài mảnh ở giữa mép
# tự né lỗ (ui/camera_hole.gd). scripts/test_screen_edges.gd giữ con số này khớp với HUD.
const CLEAR := Vector2(0.28,0.58)                            # dưới mức này là nút Khinh công (KiemTheMobile#509)

# Lề chung cho hai bên. Tai thỏ rộng, lỗ ở góc, và iOS (không báo vị trí lỗ) vẫn thụt cả hai bên như trước.
static func inset(screen:Vector2,safe:Rect2,holes:Array) -> float:
	var beside := holes.filter(func(hole): return hole.position.x<safe.position.x or hole.end.x>safe.end.x)
	if beside and beside.all(func(hole): return hole.position.y>=CLEAR.x*screen.y and hole.end.y<=CLEAR.y*screen.y):
		return 0.0
	return maxf(safe.position.x,screen.x-safe.end.x)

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

func session() -> Dictionary:
	remember_login()
	if gateway.take_switch():
		perform("reconnect",{})
	frames.record(Engine.get_process_frames(),Time.get_ticks_usec()/1000000.0)
	var data := gateway.snapshot()
	if data.phase!="playing":
		if data.phase!="loading_region" and library.reading_scene():
			library.retire_scene()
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
	player = data.role
	name_places(data.dojo)
	if data.phase=="playing":
		stock_places()
	if data.has("spectator"):
		follow_control(data.spectator)
	elif data.phase=="playing":
		data.guide_progress = guides.read(player)
	if data.transfer:
		load_pending()
	if data.phase in ["guest","authenticating","lost"]:
		data.saved = accounts.rows()
		if login_refusal:
			data.failure = login_refusal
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
		# Gói nhạc chưa có trong máy thì tải ở bước này, nặng gần nửa gói hình.
		var tune:Dictionary = loading.get("music",{})
		if stage=="music" and tune.get("total",0)>0:
			return {"name":loading.name,"actors":false,"percent":10+floori(10.0*received(tune)/tune.total),"message":"Đang đọc dữ liệu nhạc nền bản đồ"}
		var status := {"name":loading.name,"actors":loading.actors,"stage":stage}
		if stage=="components" and not loading.has("parts") and gateway.pending_map()>0:
			status.region = maps.get(str(gateway.pending_map()),{})
			status.spawn = gateway.spawn()
		return status
	# Chưa có danh mục của bản đồ thì chưa biết phải tải bao nhiêu.
	var percent := clampi(floori(100.0*(loading.done+received(loading))/loading.total),0,100) if loading.total>0 else 0
	var status := {"name":loading.name,"actors":loading.actors,"percent":percent}
	if loading.has("retry_message"):
		status.message = loading.retry_message
		status.retry_title = loading.map_title
	return status

# Số byte của gói đang tải dở.
static func received(transfer:Dictionary) -> int:
	var count:int = transfer.get("waiting_bytes",0)
	return count+transfer.request.get_downloaded_bytes() if transfer.has("request") else count

const LOGIN_OPS := ["login","login_saved","forget_account","server","select","create","reconnect"]
const Grip = preload("../../libs/gamedata/src/module.gd").Watch.Grip
# Câu lỗi khi trang không cấp được vé điều khiển, hiện thay câu của kênh xem.
var control_page = preload("control_page.gd").new()
var refusal := ""
var refusal_until := 0

# Người chơi bấm Điều khiển, Hủy hoặc Trả lại cho bot.
func control(op:String):
	if op=="control_return":
		control_page.cancel()
		gateway.perform(op,{})
	elif control_page.available():
		refusal = ""
		control_page.ask()

# Đưa vé trang vừa cấp vào kênh xem, và ghép trạng thái của trang vào quyền.
func follow_control(watch:Dictionary):
	var now := Time.get_ticks_msec()
	if not control_page.available():
		watch.grip = Grip.NONE
		return
	if watch.lost:
		control_page.reask(now)
	var answer:Dictionary = control_page.poll()
	if answer.has("ticket"):
		gateway.perform("control_take",answer)
	elif answer.has("error") and not watch.lost:
		refusal = answer.error
		refusal_until = now+REFUSAL_MS
	if control_page.asking() and watch.grip==Grip.BOT:
		watch.grip = Grip.ASKING
		# Câu báo của lượt trước. Vé tới thì spectator_control.gd tự xóa.
		watch.note = ""
	# Câu này mới hơn mọi câu của worker, vì mỗi lần xin lại đều xóa nó.
	if refusal and now<refusal_until:
		watch.note = refusal

const REFUSAL_MS := 6000

func perform(op:String,data:Dictionary):
	if gateway.spectating() and op in LOGIN_OPS:
		return
	if op=="save_guide":
		guides.save(player,data)
		return
	if op=="server":
		guides.enter(gateway.address(),data.id)
	if op=="watch":
		data.control = control_page.available()
	if op=="forget_account":
		accounts.forget(data.user)
		return
	if op=="login_saved":
		var password:String = accounts.password(data.user)
		if password.is_empty():
			login_refusal = "Không mở được mật khẩu đã lưu, hãy nhập lại tài khoản và mật khẩu."
			return
		op = "login"
		data = {"user":data.user,"password":password,"remember":true}
	if op=="login":
		login_refusal = ""
		accounts.wanted = data.get("remember",false)
	elif op in ["server","select"]:
		note_play(op,data)
	if op in ["select","create","reconnect"]:
		gateway.set_release(library.app_version(),library.version())
	if trace.enabled():
		match op:
			"login": trace.begin("login")
			"server": trace.begin("select_server")
			"select","create","reconnect": trace.ensure_enter()
	await gateway.perform(op,data)
	remember_login()
	if op=="create":
		note_play(op,data)
	if trace.journey() and op in ["login","server","select","create","reconnect"]:
		match gateway.phase():
			"servers": trace.finish("server_select_ui")
			"roster","creation": trace.finish("role_list_ready")
			"guest","role_error","lost","disconnected": trace.finish("failed")
	if op not in ["select","create","reconnect"]:
		return
	await load_pending()

func queue_tiles(plan:Dictionary):
	if loading.get("stage")=="components" and not loading.has("parts"):
		loading.parts = plan

func interrupted(id:int,flow:int) -> bool:
	if gateway.pending_map()==id:
		return false
	if flow and flow==trace.journey():
		trace.finish("interrupted")
	loading = {}
	clear_tiles()
	local_preview = null
	speakers.change(null)
	return true

func load_pending():
	var id:int = gateway.pending_map()
	if id<=0:
		return
	while loading:
		await get_tree().process_frame
		if gateway.pending_map()!=id:
			return
	if ahead:
		ahead.stop = true
	trace.loading(id)
	library.retire_scene()
	clear_tiles()
	local_preview = null
	var flow:int = trace.journey()
	if not speakers.in_login():
		speakers.change(null)
	var definition:Dictionary = maps.get(str(id),{})
	loading = {"name":definition.get("Name",""),"done":0,"total":0,"actors":false}
	if flow:
		loading.measure = {}
	if definition.is_empty():
		trace.finish("resource_error")
		await gateway.finish_region(false,false,"Không thể tải bản đồ ID = %d. Hãy thoát Game, thử lại hoặc liên hệ với hỗ trợ để được giúp đỡ!"%id,"Lỗi nghiêm trọng")
		loading = {}
		return
	while library.busy():
		await get_tree().process_frame
	if interrupted(id,flow):
		return
	trace.mark("map_resources")
	if id!=loaded_map:
		pending = await library.load_region(id,definition,loading)
		if pending.is_empty():
			if flow and flow==trace.journey():
				trace.prepared_region(flow,loading.measure)
				trace.resources(loading.measure)
			if interrupted(id,flow):
				return
			trace.finish("resource_error")
			await gateway.finish_region(false,loading.get("response_code")==404,
				loading.get("map_error",""),loading.get("map_title",""))
			loading = {}
			return
		loaded_map = id
	else:
		await library.prepare_region(id,loading)
	if interrupted(id,flow):
		return
	if flow:
		trace.prepared_region(flow,loading.measure)
	# A slot outside the map completes immediately. Each valid WebP is
	# checked before the cover closes, including those outside the camera.
	var plan:Dictionary = loading.get("parts",{})
	if plan:
		focus(plan.slots)
		var total:int = plan.slots.size()
		var done:int = total-library.left_tiles()
		if done:
			loading.tile_percent = tile_percent(done,total)
			await get_tree().process_frame
			if interrupted(id,flow):
				return
		var slice_start := Time.get_ticks_usec()
		while library.left_tiles():
			var layer := library.next_tile()
			var ready := await library.prepare_tile(layer,plan.visible.has(layer))
			if interrupted(id,flow):
				return
			if not ready:
				clear_tiles()
				trace.finish("resource_error")
				await gateway.finish_region(false,false,tile_error(id,layer))
				loading = {}
				return
			done += 1
			loading.tile_percent = tile_percent(done,total)
			# Batch short local reads while leaving time for the cover to draw.
			if done==total or Time.get_ticks_usec()-slice_start>=3000:
				await get_tree().process_frame
				if interrupted(id,flow):
					return
				slice_start = Time.get_ticks_usec()
	if flow and flow==trace.journey():
		trace.mark("minimap")
	loading.stage = "minimap"
	await get_tree().process_frame
	if interrupted(id,flow):
		return
	if definition.get("ShowMiniMap",false):
		local_preview = await library.preview(id,loading.get("measure"))
		if interrupted(id,flow):
			return
	if flow and flow==trace.journey():
		trace.resources(loading.measure)
	speakers.change(loading.get("track"),true)
	if flow and flow==trace.journey():
		trace.mark("map_2d_ready")
	loading.stage = "complete"
	await get_tree().create_timer(0.1).timeout
	if interrupted(id,flow):
		return
	loading.actors = true
	loading.done = maxi(1,loading.total)
	print("REGION_ASSETS_READY ",id)
	trace.mark("wait_server")
	if speakers.in_login():
		speakers.attach(loading.get("track"))
	await gateway.finish_region(true)
	if flow and flow==trace.journey():
		if gateway.phase()=="playing":
			trace.mark("scene_config_begin")
		else:
			trace.finish("enter_failed")
	loading = {}

func take_region() -> Dictionary:
	var data := pending
	pending = {}
	return data

# The first 20 percent of the tile stage is the map data itself.
static func tile_percent(done:int,total:int) -> int:
	return 20+floori(75.0*done/total)

func audio(state:Dictionary,muted:bool):
	speakers.set_owner_role(state.get("voice_owner",0))
	if muted:
		speakers.stop_spells()
	elif state.has("skill_sounds"):
		speakers.play_spells(state.skill_sounds,state.display[1],frames.fps)
	var audible:Dictionary = {} if muted else state.get("voices",{}).duplicate()
	if not muted:
		var statuses:Dictionary = state.get("role_status",{})
		for actor in state.get("players",[]):
			if actor.has("sound") and speakers.has(actor.sound):
				audible[actor.id] = {"action":actor.playback,"first":true,"clip":speakers.clip(actor.sound),
					"serial":statuses.get(actor.id,{}).get("serial",0)}
				if actor.has("prefs"):
					audible[actor.id].volume = actor.prefs[1]
	speakers.sync_units(audible,state.display[1] if state.has("display") else 100)
	if state.has("display"):
		speakers.set_voice_level(state.display[1])
	if muted:
		speakers.speak("",0,"")
	elif not state.has("paused_model"):
		speakers.speak(state.get("voice_pose",state.action),state.get("voice_cycle",floori(state.fraction)),state.cue)

func preview(id:int) -> Texture2D:
	if id==loaded_map and local_preview:
		return local_preview
	return await library.preview(id,null)

func background(delta:float,level:int,phase:String):
	if phase=="playing" or (phase=="loading_region" and loading.get("stage")=="complete"):
		speakers.advance(delta,level)
	elif phase not in ["entering","loading_region"]:
		if windowed:
			clear_tiles()
		local_preview = null
		if phase in ["guest","lost","authenticating","servers","roster","creation","loading_villages","creating","role_error"]:
			var request := speakers.begin_login()
			if request:
				speakers.login_ready(request,await library.music("login"))
				if OS.has_feature("qa_load_perf") and trace.enabled() and speakers.login_playing():
					print("QA_LOGIN_MUSIC_STARTED")
		elif speakers.in_login() or speakers.playing_map():
			speakers.change(null)

func spell_clip(job:Dictionary) -> Dictionary:
	if job.phase=="Cast":
		return await library.cast_sound(job.name)
	return await library.spell_clip(job.id,job.phase,job.direction)
