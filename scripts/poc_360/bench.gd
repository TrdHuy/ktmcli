extends Node2D
# Cấu hình qua tham số dòng lệnh: --case=<json>[;<json>...]
# case: {mode, variant, count, clip, warm, seconds, seed}. Kết quả in một dòng "KTMBENCH {json}".
const Pack = preload("pack.gd")
const Sprites = preload("res://src/game/stage/sprites.gd")
const MeshStage = preload("mesh_stage.gd")
const CLIPS := {"idle":[0,10,0.1],"throw":[10,8,0.12]}
var pack
var stage:Node2D
var players := []
var actors := []
var elapsed := 0.0
var samples := PackedFloat32Array()
var script_time := PackedFloat32Array()
var recording := false
var last := 0

func _ready():
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	RenderingServer.set_default_clear_color(Color8(74,79,92))
	run.call_deferred()

func option(key:String) -> String:
	for a in OS.get_cmdline_args()+OS.get_cmdline_user_args():
		if a.begins_with("--"+key+"="):
			return a.get_slice("=",1) if a.count("=")==1 else a.substr(key.length()+3)
	return ""

func say(kind:String,data:Dictionary):
	data.kind = kind
	var line := JSON.stringify(data)
	while line.length()>700:                      # log Android cắt dòng dài
		print("KTMBENCH# "+line.left(700))
		line = line.substr(700)
	print("KTMBENCH "+line)

func run():
	var text := option("case")
	var file := "/sdcard/Android/data/synclab.wayfarer.bench/files/case.txt"
	if text.is_empty() and OS.has_feature("android") and FileAccess.file_exists(file):
		text = FileAccess.get_file_as_string(file).strip_edges()
	if text.is_empty():
		text = '{"mode":"bench","variant":"S","count":50,"clip":"mixed","warm":2,"seconds":4}'
	if text.begins_with("b64:"):
		text = Marshalls.base64_to_utf8(text.substr(4))
	say("device",{"model":OS.get_model_name(),"gpu":RenderingServer.get_video_adapter_name(),"api":RenderingServer.get_video_adapter_api_version(),"godot":Engine.get_version_info().string,"debug":OS.is_debug_build(),"size":[get_window().size.x,get_window().size.y],"vsync":DisplayServer.window_get_vsync_mode(),"astc":OS.has_feature("astc")})
	for part in text.split(";"):
		var job = JSON.parse_string(part)
		await call(job.mode,job)
	say("done",{})
	get_tree().quit()

func memory() -> Dictionary:
	return {"texture":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),"buffer":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),"static":OS.get_static_memory_usage()}

func clear():
	if stage:
		stage.queue_free()
		stage = null
	players = []
	actors = []
	pack = null
	for i in 5:
		await get_tree().process_frame

func open(variant:String) -> Dictionary:
	var before := memory()
	var t := Time.get_ticks_usec()
	pack = Pack.new()
	pack.load_variant(variant)
	var cpu := Time.get_ticks_usec()-t
	await RenderingServer.frame_post_draw
	var after := memory()
	return {"load_ms":cpu/1000.0,"visible_ms":(Time.get_ticks_usec()-t)/1000.0,"texture":after.texture-before.texture,"buffer":after.buffer-before.buffer,"static":after.static-before.static,"texture_bytes":pack.texture_bytes,"mesh_bytes":pack.mesh_bytes,"textures":pack.texture_count}

func populate(count:int,clip:String,random:int):
	var rng := RandomNumberGenerator.new()
	rng.seed = random
	var area := get_viewport_rect().size
	stage = MeshStage.new() if pack.meshes else Sprites.new()
	add_child(stage)
	for i in count:
		var kind:String = clip if clip!="mixed" else ["idle","throw"][rng.randi()%2]
		actors.append([rng.randi()%8,CLIPS[kind],rng.randf()*2.0])
		var entry := {"id":i+1,"pos":Vector2(rng.randf_range(60,area.x-60),rng.randf_range(110,area.y-30)),"title":"","lift":0.0}
		if pack.meshes:
			entry.sheet = pack.textures[actors[i][0]][0]
		players.append(entry)
	advance(0)

func advance(delta:float):
	elapsed += delta
	for i in players.size():
		var a:Array = actors[i]
		var frame:int = a[1][0]+int((elapsed+a[2])/a[1][2])%int(a[1][1])
		if pack.meshes:
			players[i].mesh = pack.meshes[a[0]][frame]
		else:
			players[i].parts = pack.parts[a[0]][frame]
	stage.render({"players":players,"display":[0,0,0,0,0,1,0,0,0,0,0,0,0,1],"trial":{"actors":0},"focus":Vector2.ZERO,"origin":Vector2.ZERO,"area":Rect2(),"elapsed":elapsed,"title":"","outfit":[],"role_headers":true,"action":""})

func _process(delta:float):
	if not stage:
		return
	var t := Time.get_ticks_usec()
	if recording:
		samples.append((t-last)/1000.0)
	last = t
	advance(delta)
	if recording:
		script_time.append((Time.get_ticks_usec()-t)/1000.0)

static func spread(list:PackedFloat32Array) -> Dictionary:
	var s := list.duplicate()
	s.sort()
	var total := 0.0
	for x in s:
		total += x
	var n := s.size()
	return {"mean":total/n,"p50":s[n/2],"p95":s[int(n*0.95)],"p99":s[int(n*0.99)]}

func bench(job:Dictionary):
	await clear()
	var result := {"empty":memory()}
	var opened := {}
	if job.variant!="none":
		opened = await open(job.variant)
		populate(int(job.count),job.clip,int(job.get("seed",360)))
	say("ready",job.duplicate())
	await get_tree().create_timer(job.warm).timeout
	result.merge({"job":job,"load":opened})
	var windows := []
	for i in int(job.get("reps",1)):
		windows.append(await window(job.seconds))
	result.windows = windows
	result.fps = windows[0].fps
	result.frame = windows[0].frame
	result.after = memory()
	say("bench",result)

func window(seconds:float) -> Dictionary:
	var view := get_viewport().get_viewport_rid()
	samples.clear()
	script_time.clear()
	var cpu := PackedFloat32Array()
	var gpu := PackedFloat32Array()
	recording = true
	var until := Time.get_ticks_msec()+int(seconds*1000)
	var frames := 0
	var begin := Time.get_ticks_usec()
	last = begin
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		frames += 1
		if not stage:
			var t := Time.get_ticks_usec()
			samples.append((t-last)/1000.0)
			last = t
	recording = false
	var result := {"fps":frames*1e6/(Time.get_ticks_usec()-begin),"frame":spread(samples),"render_cpu":spread(cpu),"render_gpu":spread(gpu),"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)}
	if script_time:
		result.script = spread(script_time)
	return result

# Nạp lạnh rồi bỏ rồi nạp lại trong cùng tiến trình.
func reload(job:Dictionary):
	await clear()
	var base := memory()
	var runs := []
	for i in int(job.get("times",5)):
		runs.append(await open(job.variant))
		await clear()
	var after := memory()
	say("reload",{"job":job,"runs":runs,"left":{"texture":after.texture-base.texture,"buffer":after.buffer-base.buffer,"static":after.static-base.static}})

# Trục "số asset khác nhau": nạp N action thật, mỗi action đủ 8 hướng, giữ nguyên rồi chờ máy ngoài đo PSS.
func assets(job:Dictionary):
	await clear()
	var base := memory()
	var astc:bool = job.variant.contains("x")
	var name:String = job.variant.left(1)
	var list:Array = JSON.parse_string(FileAccess.get_file_as_string("res://poc_360/data46/actions.json"))
	var held := []
	var bytes := 0
	var t := Time.get_ticks_usec()
	for i in int(job.count):
		for d in 8:
			var path := "res://poc_360/data46/%s/%s_%d" % [name,list[i][0],d]
			held.append(Pack.frames(path))
			for k in (3 if name=="S" else 1):
				var picture := Pack.image("%s_%d"%[path,k],astc)
				bytes += picture.get_data_size()
				held.append(ImageTexture.create_from_image(picture))
		await get_tree().process_frame
	var took := (Time.get_ticks_usec()-t)/1000.0
	# Vẽ mỗi texture một lần để driver thật sự cấp bộ nhớ.
	var touch := Node2D.new()
	touch.draw.connect(func():
		var x := 0
		for h in held:
			if h is Texture2D:
				touch.draw_texture_rect(h,Rect2(x%1200,x/1200*8,8,8),false)
				x += 8)
	add_child(touch)
	for i in 10:
		await get_tree().process_frame
	var after := memory()
	say("assets",{"job":job,"bytes":bytes,"load_ms":took,"texture":after.texture-base.texture,"buffer":after.buffer-base.buffer,"static":after.static-base.static})
	say("ready",job.duplicate())
	await get_tree().create_timer(job.hold).timeout
	touch.queue_free()

# Chụp từng frame của tám hướng để so hình.
func shots(job:Dictionary):
	await clear()
	await open(job.variant)
	stage = MeshStage.new() if pack.meshes else Sprites.new()
	add_child(stage)
	get_window().size = Vector2i(1280,720)
	for i in 8:
		actors.append([i,[0,1,1.0],0.0])
		var entry := {"id":i+1,"pos":Vector2(80+i*140,160),"title":"","lift":0.0}
		if pack.meshes:
			entry.sheet = pack.textures[i][0]
		players.append(entry)
	for f in Pack.FRAMES:
		for a in actors:
			a[1] = [f,1,1.0]
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().get_region(Rect2i(0,20,1130,180)).save_png("%s/%s_%02d.png"%[job.out,job.variant,f])
