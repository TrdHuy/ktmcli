extends "test_spectator.gd"

# Bốn cửa của infra bọc đúng services.gd (đợt 3 của #154):
# - Frame có đủ khóa của session(), trỏ tới chính bảng đó, và tin một lần nằm đúng trong một Frame. Luồng phát lại là
#   bản ghi của test_spectator.gd, đi qua WebSocket thật.
# - Đang xem bot thì không lệnh nào ra khỏi máy. Mật khẩu không vào Frame.
# - Phiếu tải, ảnh màn khởi động và bản ghi âm.
# KTM_FRAME_COST=1 in thêm thời gian tạo Frame.
const Module = preload("res://src/infra/module.gd")
const Infra = preload("res://src/infra/infra.gd")
const Data = preload("res://libs/gamedata/src/module.gd")
const Content = preload("res://src/infra/content.gd")
const Sound = preload("res://src/infra/sound.gd")
const Recorder = preload("res://src/infra/content/voice_recorder.gd")
const Art = preload("res://src/infra/content/first_screen.gd")
const Store = preload("res://src/infra/content/cache_store.gd")
const PARTS := ["link","hero","world","events","replies"]
# Khóa session() không nằm trong một trường cùng tên: phase ở Frame, spectator ở Frame.watch, transfer là việc của infra.
const ELSEWHERE := ["phase","spectator","transfer"]
# Khóa services.gd chỉ thêm khi cần; vắng mặt thì trường về giá trị mặc định.
const SOMETIMES := ["dojo","saved","login_wait","loading","gm_help","guide_progress"]

# services.gd thật, giữ lại bảng session() gốc và tên các lệnh đi qua.
class Tap extends "res://src/infra/services.gd":
	var last := {}
	var ops := []
	var hold := false
	var deaf := false

	func start_voice() -> bool:
		return not deaf and super()

	func session() -> Dictionary:
		# Không có gói map: coi map sắp vào là map đang mở.
		loaded_map = gateway.link.driver.map_id
		last = super()
		return last

	func perform(op:String,data:Dictionary):
		ops.append(op)
		if not hold:
			await super(op,data)

func command(op:String,data:={}) -> Module.Command:
	var result := Module.Command.new()
	result.op = op
	result.data = data
	return result

func job(kind:int,request:={}) -> Module.Job:
	var result := Module.Job.new()
	result.kind = kind
	result.request = request
	return result

func fields(value:Object) -> Array:
	return value.get_property_list().filter(func(p): return p.usage&PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return p.name)

func same(left,right) -> bool:
	if typeof(left)!=typeof(right):
		return false
	return is_same(left,right) if left is Dictionary or left is Array else left==right

func open(tap:Tap) -> Infra:
	var infra := Infra.new(tap)
	root.add_child(infra)
	return infra

# So từng trường với bảng session() vừa lấy trong cùng lần gọi.
func compare(frame:Data.Frame,data:Dictionary) -> bool:
	var known := ELSEWHERE.duplicate()
	assert(frame.phase==data.phase and frame.phase in Data.Frame.PHASES)
	for part in PARTS:
		var value:Object = frame.get(part)
		var fresh:Object = value.get_script().new()
		for name in fields(value):
			assert(not name in known,name)
			known.append(name)
			if data.has(name):
				assert(same(value.get(name),data[name]),"%s.%s"%[part,name])
			else:
				assert(name in SOMETIMES and value.get(name)==fresh.get(name),"%s.%s"%[part,name])
	for key in data:
		assert(key in known,"khóa %s không có trong Frame"%key)
	assert(frame.watch.active==data.has("spectator"))
	var idle := Data.Watch.new()
	for name in fields(frame.watch):
		if name!="active":
			var right:bool = same(frame.watch.get(name),data.spectator[name]) if frame.watch.active else frame.watch.get(name)==idle.get(name)
			assert(right,"watch.%s"%name)
	return true

func check_frame_live() -> bool:
	var tap := Tap.new()
	var infra := open(tap)
	var link = infra.connection()
	assert(compare(link.poll(),tap.last))
	# Vào game không cần server: chỉ đặt trạng thái của driver, không để khung nào của engine xen vào.
	var driver = tap.gateway.link.driver
	tap.gateway.link.phase = "playing"
	driver.active = true
	driver.role_id = BOT
	driver.character = Proto.decode("role_data",role_data(),[1])
	driver.character[43] = 1
	driver.tips = ["một","hai"]
	driver.prompts = [{"id":1}]
	driver.chat = [{"text":"chào"}]
	driver.item_hints = [{"item":1}]
	driver.windows = [{"kind":1}]
	driver.rejection = {"code":3}
	driver.portal_error = "cổng đóng"
	driver.progress_event = {"duration":5}
	driver.challenge = "mã"
	var frame:Data.Frame = link.poll()
	assert(compare(frame,tap.last))
	assert(tap.last.has("gm_help"))
	var first := frame.events
	assert(first.tip=="một" and first.prompt.id==1 and first.chat.size()==1 and first.item_hints.size()==1)
	assert(first.windows.size()==1 and first.rejection.code==3 and first.portal_error=="cổng đóng")
	assert(first.progress.duration==5 and first.challenge=="mã")
	# Bảng sống: đúng bảng của driver.
	assert(is_same(frame.world.nearby,driver.peers) and is_same(frame.world.monsters,driver.population.stage.live))
	assert(is_same(frame.world.residents,driver.population.residents) and is_same(frame.world.drops,driver.population.drops))
	# Khung sau chỉ còn tin chưa phát, và không ghi đè tin của khung trước.
	frame = link.poll()
	assert(compare(frame,tap.last) and frame.events!=first and frame.events.tip=="hai" and first.tip=="một")
	assert(frame.events.chat.is_empty() and frame.events.item_hints.is_empty() and frame.events.challenge==null)
	assert(frame.events.windows.is_empty() and frame.events.rejection.is_empty() and frame.events.portal_error.is_empty())
	assert(link.poll().events.tip.is_empty())
	# Lệnh: trong game nhận mọi op của PLAY, ngoài game không nhận op nào.
	tap.hold = true
	tap.ops.clear()
	for op in Module.Command.PLAY:
		link.send(command(op))
	assert(tap.ops==Module.Command.PLAY.keys(),str(tap.ops))
	tap.ops.clear()
	for phase in Data.Frame.PHASES:
		if phase!="playing":
			tap.gateway.link.phase = phase
			link.send(command("mount"))
	assert(tap.ops.is_empty())
	for op in Module.Command.ENTRY:
		assert(await link.enter(command(op))==tap.gateway.link.phase)
	assert(tap.ops==Module.Command.ENTRY.keys())
	infra.queue_free()
	print("PASS infra Frame matches session() field by field and one-shot news appears once")
	return true

# Đi hết một phiên xem bot qua cửa của infra. Số tin phải bằng số tin test_spectator.gd biết trước.
func check_frame_replay() -> bool:
	var sent := Link.total_sent
	var dashboard := Dashboard.new()
	var tap := Tap.new()
	var infra := open(tap)
	tap.maps = {"6":{"Name":"sáu"},"35":{"Name":"ba lăm"}}
	var link = infra.connection()
	link.watch("ws://127.0.0.1:%d/watch/qa-bot"%dashboard.start(),TICKET)
	var driver = tap.gateway.link.driver
	var stream := record(0,frame(104,role_data()))+record(2,PackedByteArray())
	for row in fixture():
		stream += record(row[0],frame(row[1],row[2]))
		if row[0]==SpectatorLink.Record.BOT and row[1]==45009:
			stream += record(0,frame(45010,cast_echo(row[2])))
	stream += record(0,frame(183,str(BOT).to_utf8_buffer()))
	stream += record(0,frame(119,Proto.encode("monster_realive_data",{1:BOT,2:960,3:910,4:5,5:0,6:180,7:50,8:30})))
	var phases := []
	var steering := []
	var casts := []
	var skills := []
	var progress := {}
	var written := false
	var settled := 0
	var frames := 0
	var deadline := Time.get_ticks_msec()+20000
	while settled<10 and Time.get_ticks_msec()<deadline:
		await process_frame
		dashboard.poll()
		if dashboard.open() and not written:
			written = true
			assert(dashboard.peer.put_packet(stream.slice(0,stream.size()/3))==OK)
			assert(dashboard.peer.put_packet(stream.slice(stream.size()/3))==OK)
		var view:Data.Frame = link.poll()
		frames += 1
		assert(compare(view,tap.last) and view.watch.active)
		assert(not TICKET in var_to_str(tap.last))
		if phases.is_empty() or phases.back()!=view.phase:
			phases.append(view.phase)
		if view.link.loading.has("stage"):
			progress[view.link.loading.stage] = true
		steering.append_array(view.events.steering)
		casts.append_array(view.events.casts)
		skills.append_array(view.events.skill_events)
		if view.phase=="playing" and driver.map_id==35 and driver.socket.backlog()==0 and driver.spectator_frames.is_empty():
			settled += 1
	assert(phases==["entering","loading_region","playing","loading_region","playing"],str(phases))
	assert(progress.has_all(["components","minimap","complete"]),str(progress))
	# The bot walked and stopped while map 35 loaded: it stands at the stop at once (#245).
	assert(steering.filter(func(e): return e.has("from")).is_empty())
	assert(steering.filter(func(e): return e.has("continue_from"))==[{"continue_from":Vector2(958,908)}])
	assert(steering.filter(func(e): return e.has("revive")).size()==1)
	assert(casts.filter(func(c): return c.has("id")).size()==2)
	assert(skills.filter(func(r): return r[1]==BOT and r[3]==1 and r[4]==958 and r[5]==908).size()==2)
	assert(infra.frame.hero.vitals.level==12 and driver.population.monsters.size()==4 and infra.frame.world.monsters.size()>0)
	assert(infra.frame.watch.name=="QA-Bot" and infra.frame.link.ping==-1)
	if OS.get_environment("KTM_FRAME_COST")=="1":
		measure(tap,link)
	# Đang xem bot: mọi lệnh đều dừng trong infra, kể cả khi phase là playing.
	tap.ops.clear()
	for op in Module.Command.PLAY:
		link.send(command(op))
	for op in Module.Command.ENTRY:
		assert(await link.enter(command(op,{"user":"a","password":"b"}))=="playing")
	for op in Module.Command.VOICE:
		assert(await infra.sound().voice(command(op,{"id":"1","to":"","channel":0}))=="")
	assert((await link.account("register",{"user":"a"})).is_empty())
	assert(tap.ops.is_empty() and not tap.recorder.recording())
	for i in 10:
		await process_frame
		dashboard.poll()
		link.poll()
	assert(tap.gateway.link.phase=="playing" and dashboard.received==0 and Link.total_sent==sent and driver.socket.refused==0)
	infra.queue_free()
	dashboard.listener.stop()
	print("PASS infra spectator replay: ",frames," frames match session(), phases ",phases,", 0 bytes sent")
	return true

func measure(tap:Tap,link):
	const ROUNDS := 5000
	var began := Time.get_ticks_usec()
	for i in ROUNDS:
		tap.session()
	var table := Time.get_ticks_usec()-began
	began = Time.get_ticks_usec()
	for i in ROUNDS:
		link.poll()
	var whole := Time.get_ticks_usec()-began
	print("FRAME_COST session_us=%.2f poll_us=%.2f frame_us=%.2f"%[float(table)/ROUNDS,float(whole)/ROUNDS,float(whole-table)/ROUNDS])

func contains(value,secret:String) -> bool:
	if value is Object:
		return value.get_script()!=null and fields(value).any(func(name): return contains(value.get(name),secret))
	return secret in var_to_str(value)

func check_password() -> bool:
	const SECRET := "mat-khau-thu-9x"
	var tap := Tap.new()
	var infra := open(tap)
	var link = infra.connection()
	tap.hold = true
	await link.enter(command("login",{"user":"qa","password":SECRET,"remember":true}))
	tap.gateway.link.phase = "authenticating"
	tap.gateway.link.driver.login_wait = "login"
	# Driver giữ mật khẩu tới lần poll sau khi dịch vụ tài khoản đồng ý. Máy này không lưu được tài khoản.
	tap.gateway.link.driver.accepted_login = ["qa",SECRET]
	var frame:Data.Frame = link.poll()
	assert(frame.link.login_wait=="login" and not contains(frame,SECRET))
	assert(contains(["x",SECRET],SECRET) and tap.gateway.link.driver.accepted_login.is_empty())
	tap.gateway.link.phase = "guest"
	assert(link.poll().link.login_wait.is_empty())
	assert(infra.device().saved_account().is_empty() or infra.device().launch().remembers)
	infra.queue_free()
	print("PASS infra keeps the password out of Frame")
	return true

class Bytes:
	func get_downloaded_bytes() -> int:
		return 25

# Bản giả của gói nội dung và phiên: nhớ lời gọi, trả lại chính tham số.
class Desk extends "res://src/infra/content/library.gd":
	signal go
	var calls := []
	var progress := {}
	var held := 0

	func note(name:String,arguments:Array) -> Dictionary:
		calls.append(name)
		return {"call":name,"with":arguments}
	func unit_clip(a,b,c): return note("actor",[a,b,c])
	func layers(a): return note("layers",[a])
	func spell_clip(a,b,c): return note("spell",[a,b,c])
	func preview(id,_measure): return null if id==0 else PlaceholderTexture2D.new()
	func outfit(): return note("outfit",[])
	func bonus_listing(maps): return note("listing",[maps])
	func cancel_bonus(): note("clear",[])
	func failed_pack() -> int: return 9
	func world_pack():
		await go
		return {"sha256":"a"}
	func world_art(_pack):
		held += 1
		return {"map":1}
	func release_world(): held = 0
	func bonus_download(_id,counted):
		progress = counted
		await go
		return "ok"

class Counter extends "res://src/infra/services.gd":
	func world_tiles(id:int,ids:Array,phase:String,slots:Array=[],margin:Array=[]) -> Dictionary:
		return {"with":[id,ids,phase,slots,margin]}

func finish(content,task:Module.Job,out:Array):
	out.append(await content.load_job(task))

func check_jobs() -> bool:
	const Kind := Module.Job.Kind
	var counter := Counter.new()
	counter.library.free()
	var desk := Desk.new()
	counter.library = desk
	var frame := Data.Frame.new()
	var content := Content.new(counter,frame)
	assert((await content.load_job(job(Kind.ACTOR,{"resource":"r","direction":2,"motion":"m"}))).with==["r",2,"m"])
	var ticket := {"skin":{}}
	assert(is_same((await content.load_job(job(Kind.LAYERS,ticket))).with[0],ticket))
	assert((await content.load_job(job(Kind.SPELL,{"id":3,"phase":"Hit","direction":4}))).with==[3,"Hit",4])
	assert((await content.load_job(job(Kind.OUTFIT))).call=="outfit")
	assert((await content.load_job(job(Kind.BONUS_LIST,{"maps":{"6":{}}}))).with==[{"6":{}}])
	assert((await content.load_job(job(Kind.ROLLS,{"rows":[{1:4,8:"hỏng"}]}))).is_empty())
	assert((await content.load_job(job(Kind.PREVIEW,{"id":0}))).is_empty())
	assert((await content.load_job(job(Kind.PREVIEW,{"id":6}))).image is Texture2D)
	# Đóng bản đồ thế giới lúc đang tải thì không giữ lại ảnh.
	var out := []
	finish(content,job(Kind.WORLD_ART),out)
	desk.go.emit()
	assert(out==[{"map":1}] and desk.held==1)
	finish(content,job(Kind.WORLD_ART),out)
	content.release_world()
	desk.go.emit()
	assert(out.back().is_empty() and desk.held==0)
	# Tiến độ tải một bản đồ, tính như màn phần thưởng hiện nay.
	out.clear()
	var map := job(Kind.BONUS_MAP,{"id":6})
	finish(content,map,out)
	content.measure_bonus()
	assert(map.percent==0 and not map.verifying)
	desk.progress.merge({"total":200,"done":50,"request":Bytes.new()})
	content.measure_bonus()
	assert(map.percent==37 and not map.verifying)
	desk.progress.erase("request")
	desk.progress.verifying_bytes = 150
	content.measure_bonus()
	assert(map.percent==100 and map.verifying)
	desk.go.emit()
	assert(out==[{"outcome":"ok"}])
	finish(content,map,out)
	content.cancel_bonus()
	desk.go.emit()
	assert(out.back().is_empty() and "clear" in desk.calls)
	# Gói lỗi chỉ hỏi lúc đang chơi; ô nền theo phase của khung hiện tại.
	assert(content.failed_pack()==0)
	frame.phase = "playing"
	assert(content.failed_pack()==9)
	var want := Module.Tiles.new()
	want.map_id = 6
	want.ids = [1]
	want.slots = [2]
	want.margin = [3]
	assert(content.tiles(want).with==[6,[1],"playing",[2],[3]])
	for part in [counter.gateway,desk,counter.speakers,counter.recorder,counter]:
		part.free()
	print("PASS infra jobs, map bonus progress and cancelled downloads")
	return true

class Shelf extends Store:
	var doc = null
	var file := ""
	func previous():
		return doc
	func path(_item:Dictionary) -> String:
		return file

func check_first_art() -> bool:
	var tap := Tap.new()
	var infra := open(tap)
	var content = infra.content()
	var shelf := Shelf.new()
	shelf.file = "user://infra-first-%d.zip"%Time.get_ticks_usec()
	tap.library.packs.store = shelf
	const Kind := Module.Content.Art
	# Máy trắng vẫn có hình nằm sẵn trong app, chỉ chưa có hình của gói nội dung.
	assert(content.art(Kind.FIRST,1).has("nen_tai") and not content.art(Kind.FIRST,1).has(Art.BACK))
	var archive := ZIPPacker.new()
	assert(archive.open(shelf.file)==OK)
	for key in [Art.BACK,Art.LOGO]:
		assert(archive.start_file(key)==OK)
		assert(archive.write_file(Image.create(16,8,false,Image.FORMAT_RGB8).save_png_to_buffer())==OK)
		assert(archive.close_file()==OK)
	assert(archive.close()==OK)
	var item := {"group":"required","url":"intro.zip","sha256":FileAccess.get_sha256(shelf.file),
		"size":FileAccess.open(shelf.file,FileAccess.READ).get_length()}
	shelf.doc = {"schema":1,"version":"v1","min_app":1,"max_app":1,"packs":{"intro":item,
		"world":item.merged({"url":"world.zip"},true),"actors":item.merged({"url":"actors.zip"},true)}}
	# Chưa start(): chỉ phiên bản đưa vào quyết định gói trong máy dùng được hay không.
	assert(content.art(Kind.FIRST,1).has_all([Art.BACK,Art.LOGO]))
	assert(not content.art(Kind.FIRST,2).has(Art.BACK) and content.art(Kind.FIRST).is_empty())
	# Màn cấu hình: có khi tài nguyên vừa đọc xong, hết khi đã giao cho game.
	assert(content.art(Kind.CONFIG).is_empty())
	var bar := PlaceholderTexture2D.new()
	tap.library.packs.assets = {"textures":{"map_track":bar,"map_fill":bar,"map_handle":bar,"stickers":bar}}
	assert(content.art(Kind.CONFIG)=={"map_track":bar,"map_fill":bar,"map_handle":bar})
	tap.library.packs.assets = {}
	assert(content.art(Kind.CONFIG).is_empty())
	assert(DirAccess.remove_absolute(shelf.file)==OK)
	infra.queue_free()
	print("PASS infra first screen art with and without an installed pack")
	return true

func check_recording() -> bool:
	var tap := Tap.new()
	var infra := open(tap)
	var sound:Sound = infra.sound()
	var recorder:Recorder = tap.recorder.device
	const GOOD := {"ready":true}
	const BAD := {"ready":false}
	assert(sound.take_recording().is_empty())
	# Bấm dừng sau khi đã có mẫu.
	assert(recorder.record(true))
	var samples := PackedFloat32Array()
	samples.resize(Recorder.RATE)
	samples.fill(0.25)
	recorder.feed(samples)
	assert(await sound.voice(command("voice_stop"))=="")
	assert(sound.take_recording()==GOOD and sound.take_recording().is_empty())
	assert(not recorder.result_data.is_empty())
	# Mất micro giữa chừng: không có mẫu nào thì hỏng, có mẫu thì vẫn ghi được.
	assert(recorder.record(true) and sound.take_recording()==BAD and sound.take_recording().is_empty())
	assert(recorder.record(true))
	recorder.feed(samples)
	assert(sound.take_recording()==GOOD and sound.take_recording().is_empty() and not recorder.recording)
	# Bỏ bản ghi thì bỏ luôn tin chưa đọc.
	recorder.record(true)
	await sound.voice(command("voice_stop"))
	await sound.voice(command("voice_release"))
	assert(sound.take_recording().is_empty() and recorder.samples.is_empty())
	# Không mở được micro: có câu báo, và một tin để ui trả lại nút ghi.
	tap.deaf = true
	assert(await sound.voice(command("voice_begin"))==sound.NO_MICROPHONE)
	assert(sound.take_recording()==BAD and sound.take_recording().is_empty())
	infra.queue_free()
	print("PASS infra recordings: none, finished, lost microphone")
	return true

func verify():
	var results := [await check_frame_live(),await check_frame_replay(),await check_password(),await check_jobs(),
		check_first_art(),await check_recording()]
	if results.all(func(r): return r==true):
		print("PASS infra module")
		quit()
	else:
		print("FAIL infra module ",results)
		quit(1)
