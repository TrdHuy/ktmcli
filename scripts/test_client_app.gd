extends SceneTree

# So cả client: src/client_app.gd với main.gd trước đợt 3b (native/baseline.py tách ra out/truoc-module), #160.
# Mỗi bên chạy trọn vẹn trong một SubViewport riêng: driver riêng, ui thật, sự kiện chạm đi qua cây nút như trên máy.
# Hai bên nhận cùng tin và cùng cử chỉ; bài so lệnh gửi ra ngoài, màn, hộp thoại, tiếng, ảnh xin theo màn, và cả cây nút.
#
# Gốc mới đọc phiên trước rồi mới xử lý thao tác, bản cũ làm ngược lại, nên kết quả của một lần bấm được trễ một khung.
#
# - Không có out/http/v2: chỉ chạy phần khởi động và hộp thoại.
# - KTM_ORIGIN=http://127.0.0.1:41980/ (chạy scripts/serve.py): dùng gói nội dung, map và hình thật.
# - KTM_APP_SHOTS=<folder> lưu ảnh hai bên ở từng mốc, phải chạy có màn hình. KTM_APP_ONLY=<tên> chỉ chạy một phần;
#   KTM_APP_STEPS=<chặng,chặng> chỉ chạy vài chặng của phần "choi".
const Client = preload("res://src/client_app.gd")
const InfraNode = preload("res://src/infra/infra.gd")
const Device = preload("res://src/infra/device.gd")
const Loader = preload("res://src/infra/content/asset_loader.gd")
const Updater = preload("res://src/infra/content/updater.gd")
const FirstScreen = preload("res://src/infra/content/first_screen.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Direct = preload("res://src/infra/network/direct.gd")
const Frames = preload("res://tests/social_wire.gd")
const Pair = preload("test_game_module.gd")
const VIEW := Vector2i(1280,720)
const PERIOD := 47000
const LAG := 32000
const STEP := PERIOD/1000000.0
const ME := 200108
const ITEM := 100
const SWORD := 3748
# Số khung hai bên được khác nhau trước khi tính là lệch.
const PATIENCE := 3
const STRIDE := 30.0
# Thục Cương Sơn: đủ nhỏ để hai client cùng mở với hình thật trong trần 3,5 GB.
const NEXT_MAP := 103

# Gói gửi đi: [mã, nội dung], bỏ phần đuôi có giờ gửi. Nội dung nhị phân thì để dạng hex.
class Packet:
	static func read(packet:PackedByteArray) -> Array:
		var plain := packet.duplicate()
		Frames.mask_range(plain,0,plain.size(),0x8c)
		var body := plain.slice(11)
		var binary := Array(body).any(func(value): return value<32)
		return [plain.decode_u16(4),body.hex_encode() if binary else body.get_string_from_utf8()]

# Mạng thật không có socket.
class Driver extends "res://src/infra/network/driver.gd":
	func _process(_delta):
		pass
	var sent := []
	func write_frame(packet:PackedByteArray) -> Error:
		sent.append(Packet.read(packet))
		return OK
	func begin_play() -> bool:
		active = true
		return true
	func check_role_connection() -> bool:
		return true

class OldDriver extends "../out/truoc-module/src/infra/network/driver/session.gd":
	func _process(_delta):
		pass
	var sent := []
	func write_frame(packet:PackedByteArray) -> Error:
		sent.append(Packet.read(packet))
		return OK
	func begin_play() -> bool:
		active = true
		return true
	func check_role_connection() -> bool:
		return true

# Gói thật tải xong ở khung khác nhau. Giao cho hai bên trong cùng một khung, để điểm ảnh khác nhau chỉ còn là khác
# do code. Quá WAIT khung mà bên kia không xin cùng thứ thì thôi chờ; bài so lệnh và ảnh sẽ báo chỗ lệch.
class Meeting:
	const WAIT := 150
	static var arrivals := {}
	var turns := {}
	func together(what:String,wait:=WAIT):
		turns[what] = turns.get(what,0)+1
		var key := "%s#%d"%[what,turns[what]]
		arrivals[key] = arrivals.get(key,0)+1
		var since := Engine.get_process_frames()
		if arrivals[key]==2:
			arrivals[key+"@"] = since
		while Engine.get_process_frames()-since<wait and arrivals.get(key+"@",since+wait)>=Engine.get_process_frames():
			await Engine.get_main_loop().process_frame

# Hai bên dùng chung thư mục cache; mỗi gói chỉ một bên tải mỗi lúc.
class Packs extends "res://src/infra/content/updater.gd":
	static var taken := {}
	var meeting := Meeting.new()
	func install(doc:Dictionary,commit:bool,measure=null) -> bool:
		var ready := await super(doc,commit,measure)
		if ready:
			var done := status
			status = {"phase":"config","version":doc.version,"reason":"","percent":100}
			await meeting.together("nội dung",900)
			status = done
		return ready
	func ensure(item:Dictionary,progress:={}) -> bool:
		var key:String = item.sha256
		while taken.has(key):
			await get_tree().process_frame
		taken[key] = true
		var ready := await super(item,progress)
		taken.erase(key)
		return ready

class OldPacks extends "../out/truoc-module/src/infra/content/updater.gd":
	var meeting := Meeting.new()
	func install(doc:Dictionary,commit:bool,measure=null) -> bool:
		var ready := await super(doc,commit,measure)
		if ready:
			var done := status
			status = {"phase":"config","version":doc.version,"reason":"","percent":100}
			await meeting.together("nội dung",900)
			status = done
		return ready
	func ensure(item:Dictionary,progress:={}) -> bool:
		var key:String = item.sha256
		while Packs.taken.has(key):
			await get_tree().process_frame
		Packs.taken[key] = true
		var ready := await super(item,progress)
		Packs.taken.erase(key)
		return ready

# Vào map trong cùng một khung.
class Session extends "res://src/infra/network/session.gd":
	var meeting:Meeting = null
	func finish_region(loaded:bool,missing_pack:=false,map_error:="",map_title:=""):
		if meeting:
			await meeting.together("map")
		await super(loaded,missing_pack,map_error,map_title)

class OldSession extends "../out/truoc-module/src/infra/network/session.gd":
	var meeting:Meeting = null
	func finish_region(loaded:bool,missing_pack:=false,map_error:="",map_title:=""):
		if meeting:
			await meeting.together("map")
		await super(loaded,missing_pack,map_error,map_title)

# infra của bản cũ, chỉ thay phần ra khỏi máy. Mọi lời gọi đáng so ghi vào log theo kênh.
class OldFeed extends "../out/truoc-module/src/infra/services.gd":
	signal answered(reply:Dictionary)
	var log := {}
	var extra := {}
	var request := {}
	var warning := ""
	var serial := 0
	var real := false
	var given := {}
	var images := {}
	var region := {}
	func _init():
		connection.free()
		connection = OldSession.new()
		connection.driver.free()
		connection.driver = OldDriver.new()
		perf = connection.driver.perf
		content.free()
		content = OldPacks.new()
	func note(channel:String,row:Array):
		log.get_or_add(channel,[]).append(row)
	# Chỉ ghi khi đổi, cho những việc gọi mỗi khung.
	func change(channel:String,row:Array):
		var rows:Array = log.get_or_add(channel,[])
		if rows.is_empty() or rows.back()!=row:
			rows.append(row)
	func arrive(what:String,result:Variant) -> Variant:
		await content.meeting.together(what)
		return result
	func watch_request() -> Dictionary:
		return request
	func session() -> Dictionary:
		var data:Dictionary = super()
		data.merge({"rate":60.0,"charge":80},true)
		data.merge(extra.duplicate(true),true)
		return data
	func perform(op:String,data:Dictionary):
		if op=="watch":
			note("lệnh",[op,data.duplicate(true)])
			connection.spectating = true
			connection.phase = "entering"
			return
		if connection.spectating:
			return
		if op=="location":
			change("vị trí",[data.point.snapped(Vector2.ONE*4)])
		elif op=="motion":
			note("bước đi",[data.keys()])
		else:
			var order := data.duplicate(true)
			# Bản cũ đưa cả thao tác, gồm tên; phiên chỉ đọc các trường còn lại.
			order.erase("op")
			note("lệnh",[op,order])
		if op in ENTRY:
			return
		connection.perform(op,data)
	const ENTRY := ["login","server","select","new_role","create","back_login","role_back","role_exit","leave","reconnect"]
	func account_request(action:String,data:Dictionary) -> Dictionary:
		note("tài khoản",[action,data.duplicate(true)])
		if action=="cancel":
			return {}
		return await answered
	func start_update(config:Dictionary):
		note("nội dung",["kiểm",config.origin,config.app_version])
		if real:
			super(config)
	func answer_update(accepted:bool) -> bool:
		note("nội dung",["trả lời",accepted])
		if real:
			return super(accepted)
		content.status.phase = "checking" if accepted else "cancelled"
		return true
	func take_assets() -> Dictionary:
		note("nội dung",["lấy"])
		if not real:
			# Gói màn chọn nhân vật lấy bản thật, đã chép sẵn vào thư mục cache.
			content.active = {"packs":{"intro":given.intro}}
			content.assets = given.duplicate()
			content.assets.textures = given.textures.duplicate()
		return super()
	func first_screen(version:int) -> Dictionary:
		note("ảnh",["first",version])
		return images if not real else super(version)
	func login_art() -> Dictionary:
		note("ảnh",["login"])
		return images if not real else super()
	func roster_art(animation:=true) -> Dictionary:
		note("ảnh",["roster",animation])
		return super(animation)
	func release_roster():
		change("ảnh",["trả roster"])
		super()
	func take_region() -> Dictionary:
		var data := super.take_region()
		note("map",["lấy dữ liệu",data.get("id",0)])
		return data
	func queue_tiles(plan:Dictionary):
		change("map",["nền",plan.keys()])
		super(plan)
	func load_pending():
		if real:
			await super()
		elif loading.is_empty():
			var definition:Dictionary = maps.get(str(connection.pending_map()),{})
			loading = {"name":definition.get("Name",""),"stage":"components","actors":true}
			for i in 4:
				await get_tree().process_frame
			pending = region.duplicate(true)
			loaded_map = connection.pending_map()
			await connection.finish_region(true)
			loading = {}
	func world_tiles(id:int,ids:Array,phase:String,slots:Array=[],margin:Array=[]) -> Dictionary:
		return super(id,ids,phase,slots,margin) if real else {}
	func layers(request:Dictionary) -> Dictionary:
		return await arrive("áo",await super(request)) if real else {}
	func actor_clip(resource:String,direction:int,motion:String) -> Dictionary:
		return await arrive("hình",await super(resource,direction,motion)) if real else Pair.Tool.clip()
	func spell_clip(job:Dictionary) -> Dictionary:
		return await arrive("chiêu",await super(job)) if real else {}
	func preview(id:int) -> Texture2D:
		return await arrive("bản đồ nhỏ",await super(id)) if real else null
	func world_pack() -> Dictionary:
		note("bản đồ",["tải thế giới"])
		return await arrive("thế giới",await super()) if real else {}
	# Ảnh bản đồ thế giới dựng tay, nếu bài kiểm có đưa.
	func world_art(pack:Dictionary) -> Dictionary:
		return given.world if given.has("world") else super(pack)
	func release_world():
		change("bản đồ",["trả thế giới"])
		super()
	func bonus_listing(_maps) -> Dictionary:
		return {"missing":[{"id":6,"size":900,"name":"6.zip"},{"id":35,"size":800,"name":"35.zip"}]}
	func download_bonus_map(id,progress:Dictionary) -> String:
		note("quà",["tải",id])
		downloading = true
		progress.merge({"total":100,"done":40})
		for i in 6:
			await get_tree().process_frame
		progress.done = 80
		for i in 6:
			await get_tree().process_frame
		downloading = false
		return "ok"
	var downloading := false
	func clear_bonus():
		# Bản cũ gọi cả khi không có gì để thôi.
		if downloading:
			note("quà",["thôi"])
		downloading = false
		super()
	func scene_prompt() -> int:
		return serial
	func retry_scene_pack(value:int):
		note("nội dung",["thử lại gói",value])
		serial = 0
	func take_version_warning() -> String:
		var text := warning
		warning = ""
		if text:
			note("nội dung",["nhắc bản cũ"])
		return text
	func start_voice() -> bool:
		note("thoại",["bắt đầu"])
		return false
	func exchange_voice(intent:Dictionary) -> String:
		note("thoại",[intent.op])
		return "Không thể gửi tin nhắn thoại."
	func voice_session(active:bool):
		change("thoại",["phiên",active])
	func play_click(level:int):
		note("tiếng nút",[level])
	func background(delta:float,level:int,phase:String):
		change("nhạc",[level,phase])
		super(delta,level,phase)
	func audio(state:Dictionary,muted:bool):
		change("tắt tiếng",[muted])
		super(state,muted)
	func toggle_trial():
		note("đo",["đổi"])

# infra của bản mới với cùng phần thay thế. Các việc đã chuyển vào network và content thì ghi ở cửa của hai module đó.
class Gateway extends "res://src/infra/network/gateway.gd":
	var book
	func _init():
		link.free()
		link = Session.new()
		link.driver.free()
		link.driver = Driver.new()
		log = preload("res://src/infra/network/trace.gd").new(link.driver.perf)
		talk = preload("res://src/infra/network/speech.gd").new(link,voice)
		super()
	func account_request(action:String,data:Dictionary) -> Dictionary:
		book.note("tài khoản",[action,data.duplicate(true)])
		if action=="cancel":
			return {}
		return await book.answered
	func take_version_warning() -> String:
		var text:String = book.warning
		book.warning = ""
		if text:
			book.note("nội dung",["nhắc bản cũ"])
		return text

class Shelf extends "res://src/infra/content/library.gd":
	var book
	var downloading := false
	func _init():
		packs.free()
		packs = Packs.new()
		super()
	func answer(accepted:bool) -> bool:
		book.note("nội dung",["trả lời",accepted])
		if book.real:
			return super(accepted)
		packs.status.phase = "checking" if accepted else "cancelled"
		return true
	func first_screen(version:int) -> Dictionary:
		book.note("ảnh",["first",version])
		return book.images if not book.real else super(version)
	func login_art() -> Dictionary:
		book.note("ảnh",["login"])
		return book.images if not book.real else super()
	func roster_art(animated:bool) -> Dictionary:
		book.note("ảnh",["roster",animated])
		return super(animated)
	func release_roster() -> void:
		book.change("ảnh",["trả roster"])
		super()
	func layers(request:Dictionary) -> Dictionary:
		return await book.arrive("áo",await super(request)) if book.real else {}
	func unit_clip(resource:String,direction:int,motion:String) -> Dictionary:
		return await book.arrive("hình",await super(resource,direction,motion)) if book.real else Pair.Tool.clip()
	func world_pack() -> Dictionary:
		book.note("bản đồ",["tải thế giới"])
		return await book.arrive("thế giới",await super()) if book.real else {}
	func world_art(pack:Dictionary) -> Dictionary:
		return book.given.world if book.given.has("world") else super(pack)
	func release_world() -> void:
		book.change("bản đồ",["trả thế giới"])
		super()
	func bonus_listing(_maps:Dictionary) -> Dictionary:
		return {"missing":[{"id":6,"size":900,"name":"6.zip"},{"id":35,"size":800,"name":"35.zip"}]}
	func bonus_download(id:int,progress:Dictionary) -> String:
		book.note("quà",["tải",id])
		downloading = true
		progress.merge({"total":100,"done":40})
		for i in 6:
			await get_tree().process_frame
		progress.done = 80
		for i in 6:
			await get_tree().process_frame
		downloading = false
		return "ok"
	func cancel_bonus() -> void:
		if downloading:
			book.note("quà",["thôi"])
		downloading = false
		super()
	func failed_pack() -> int:
		return book.serial
	func retry_pack(value:int) -> void:
		book.note("nội dung",["thử lại gói",value])
		book.serial = 0

class Speakers extends "res://src/infra/content/speakers.gd":
	var book
	func play(_sound:String,level:int) -> void:
		book.note("tiếng nút",[level])

class NewFeed extends "res://src/infra/services.gd":
	signal answered(reply:Dictionary)
	var log := {}
	var extra := {}
	var request := {}
	var warning := ""
	var serial := 0
	var real := false
	var given := {}
	var images := {}
	var region := {}
	# Tên bản cũ dùng, để bài này đưa cùng một thứ vào hai bên.
	var connection:
		get: return gateway.link
	var content:
		get: return library.packs
	func _init():
		for part in [gateway,library,speakers]:
			part.free()
		gateway = Gateway.new()
		library = Shelf.new()
		speakers = Speakers.new()
		for part in [gateway,library,speakers]:
			part.book = self
		trace = gateway.trace()
	func note(channel:String,row:Array):
		log.get_or_add(channel,[]).append(row)
	# Chỉ ghi khi đổi, cho những việc gọi mỗi khung.
	func change(channel:String,row:Array):
		var rows:Array = log.get_or_add(channel,[])
		if rows.is_empty() or rows.back()!=row:
			rows.append(row)
	func arrive(what:String,result:Variant) -> Variant:
		await content.meeting.together(what)
		return result
	func watch_request() -> Dictionary:
		return request
	func session() -> Dictionary:
		var data:Dictionary = super()
		data.merge({"rate":60.0,"charge":80},true)
		data.merge(extra.duplicate(true),true)
		return data
	func perform(op:String,data:Dictionary):
		if op=="watch":
			note("lệnh",[op,data.duplicate(true)])
			connection.spectating = true
			connection.phase = "entering"
			return
		if connection.spectating:
			return
		if op=="location":
			change("vị trí",[data.point.snapped(Vector2.ONE*4)])
		elif op=="motion":
			note("bước đi",[data.keys()])
		else:
			var order := data.duplicate(true)
			# Bản cũ đưa cả thao tác, gồm tên; phiên chỉ đọc các trường còn lại.
			order.erase("op")
			note("lệnh",[op,order])
		if op in ENTRY:
			return
		connection.perform(op,data)
	const ENTRY := ["login","server","select","new_role","create","back_login","role_back","role_exit","leave","reconnect"]
	func start_update(config:Dictionary):
		note("nội dung",["kiểm",config.origin,config.app_version])
		if real:
			super(config)
	func take_assets() -> Dictionary:
		note("nội dung",["lấy"])
		if not real:
			# Gói màn chọn nhân vật lấy bản thật, đã chép sẵn vào thư mục cache.
			content.active = {"packs":{"intro":given.intro}}
			content.assets = given.duplicate()
			content.assets.textures = given.textures.duplicate()
		return super()
	func take_region() -> Dictionary:
		var data := super.take_region()
		note("map",["lấy dữ liệu",data.get("id",0)])
		return data
	func queue_tiles(plan:Dictionary):
		change("map",["nền",plan.keys()])
		super(plan)
	func load_pending():
		if real:
			await super()
		elif loading.is_empty():
			var definition:Dictionary = maps.get(str(gateway.pending_map()),{})
			loading = {"name":definition.get("Name",""),"stage":"components","actors":true}
			for i in 4:
				await get_tree().process_frame
			pending = region.duplicate(true)
			loaded_map = gateway.pending_map()
			await gateway.finish_region(true)
			loading = {}
	func world_tiles(id:int,ids:Array,phase:String,slots:Array=[],margin:Array=[]) -> Dictionary:
		return super(id,ids,phase,slots,margin) if real else {}
	func spell_clip(job:Dictionary) -> Dictionary:
		return await arrive("chiêu",await super(job)) if real else {}
	func preview(id:int) -> Texture2D:
		return await arrive("bản đồ nhỏ",await super(id)) if real else null
	func start_voice() -> bool:
		note("thoại",["bắt đầu"])
		return false
	func exchange_voice(intent:Dictionary) -> String:
		note("thoại",[intent.op])
		return "Không thể gửi tin nhắn thoại."
	func voice_session(active:bool):
		change("thoại",["phiên",active])
	func background(delta:float,level:int,phase:String):
		change("nhạc",[level,phase])
		super(delta,level,phase)
	func audio(state:Dictionary,muted:bool):
		change("tắt tiếng",[muted])
		super(state,muted)
	func toggle_trial():
		note("đo",["đổi"])

# Nhận trạng thái báo cho trang web.
class Probe:
	var extra := {}
	var rows := []
	func due(_now,_login) -> bool:
		return true
	func publish(name,screens,online,_hero,phase,_character,_buffers:={}):
		var row := [name,screens.duplicate(),online,phase,extra.duplicate(true)]
		if rows.is_empty() or rows.back()!=row:
			rows.append(row)

class Old extends "../out/truoc-module/main.gd":
	var state := "unknown"
	var left := []
	var probe := Probe.new()
	func _init():
		infra.free()
		infra = OldFeed.new()
		web_probe = probe
	func network_state() -> String:
		return state
	func open_store(url:String):
		left.append(url)
	func leave_game():
		left.append("thoát")
	func _process(_delta):
		pass
	func tick(delta:float):
		super._process(delta)

class Machine extends "res://src/infra/device.gd":
	var state := "unknown"
	func reachability() -> String:
		return state

class New extends "res://src/client_app.gd":
	var left := []
	var probe := Probe.new()
	func _init():
		super()
		remove_child(infra)
		infra.free()
		infra = InfraNode.new(NewFeed.new())
		infra.machine = Machine.new(infra.services)
		infra.machine.probe = probe
		add_child(infra)
		move_child(infra,0)
	func open_store(url:String):
		left.append(url)
	func quit():
		left.append("thoát")
	func _process(_delta):
		pass
	func tick(delta:float):
		super._process(delta)

var problems := []
var reported := {}
var label := ""
var ports := []
var old:Old
var now:New
var feeds := []
var views := []
var shots := OS.get_environment("KTM_APP_SHOTS")
var origin := OS.get_environment("KTM_ORIGIN")
var assets := {}
var images := {}
var ticks := 0
var begun := 0
var streaks := {}
var opening := 0
# Hộp thoại của từng bên theo thứ tự hiện ra.
var dialogs := [[],[]]
var pictures := []

func _initialize():
	start.call_deferred()

func fail(text:String):
	var where := text.get_slice(":",0)
	if problems.size()<40 and not reported.has(label+where):
		reported[label+where] = true
		problems.append("%s (khung %d): %s"%[label,ticks,text])
		if views.size()>1 and is_instance_valid(views[1]):
			var view = views[1]
			var open:Array = now.ui.actions().surface().panels.keys()
			for key in ["resource_bonus","level_up","enhance","signet","quick_items","hud","friends","family","welfare","chat","people"]:
				var part = view.get(key)
				for name in ["box","picker","popup","panel"]:
					if part.get(name) is CanvasItem and part.get(name).is_visible_in_tree():
						open.append(key+"."+name)
			print("ĐANG HIỆN ",text.left(60)," | màn che ",view.cover.visible," | nói chuyện ",view.dialogue.visible," | hộp ",view.client_dialog.visible," ",view.client_dialog.current," | ",open)

func check(ok:bool,text:String):
	if not ok:
		fail(text)

# Dựng hai bên. change(feed) chạy trước khi vào cây.
# Phần khởi động tự đặt trạng thái tải, nên không nạp gói thật kể cả khi có KTM_ORIGIN.
var staged := false

func begin(name:String,change:=func(_feed): pass,network:="unknown"):
	label = name
	streaks = {}
	dialogs = [[],[]]
	Meeting.arrivals = {}
	old = Old.new()
	now = New.new()
	old.name = "Main"
	now.name = "Main"
	old.state = network
	now.infra.machine.state = network
	feeds = [old.infra,now.infra.services]
	for feed in feeds:
		feed.given = assets
		feed.images = images
		feed.real = origin!="" and not assets.is_empty() and not staged
		feed.connection.meeting = feed.content.meeting if feed.real else null
		change.call(feed)
	for client in [old,now]:
		var port := SubViewport.new()
		port.size = VIEW
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shots else SubViewport.UPDATE_DISABLED
		root.add_child(port)
		port.add_child(client)
		ports.append(port)
	views = [old.ui,now.ui.state.view]
	await run()

func finish():
	compare_logs()
	for calm in [true,false]:
		now.ui.feel(true,calm)
		check(now.surface().calm==calm,"giảm chuyển động: client không báo cho game")
	for port in ports:
		port.queue_free()
	ports = []
	await process_frame
	await process_frame

func both(change:Callable):
	for i in 2:
		change.call(feeds[i],views[i])

func wait_until(time:int):
	while Time.get_ticks_usec()<time:
		OS.delay_usec(mini(500,maxi(1,time-Time.get_ticks_usec())))

# Một khung của hai bên.
func run(count:=1):
	for turn in count:
		ticks += 1
		wait_until(begun+PERIOD)
		begun = Time.get_ticks_usec()
		seed(ticks)
		old.tick(STEP)
		wait_until(begun+LAG)
		seed(ticks)
		now.tick(STEP)
		await process_frame
		observe()

func press(point:Vector2,down:bool,index:=0):
	for port in ports:
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = point
		event.pressed = down
		port.push_input(event,true)

func drag(point:Vector2,index:=0):
	for port in ports:
		var event := InputEventScreenDrag.new()
		event.index = index
		event.position = point
		port.push_input(event,true)

# Nhấn rồi nhả ở từng bên: nhấn ở bên kia làm nút đang giữ ở bên này mất lần bấm.
func click(points:Array):
	for side in 2:
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = points[side]
			event.global_position = points[side]
			event.pressed = down
			ports[side].push_input(event,true)

func tap(point:Vector2,rest:=6):
	press(point,true)
	await run()
	press(point,false)
	await run(rest)

# Bản đồ nhỏ của hai client nằm khác chỗ (KiemTheMobile#309), nên mỗi bên chạm vào giữa bản đồ của mình.
func tap_radar():
	for down in [true,false]:
		for side in 2:
			var event := InputEventScreenTouch.new()
			event.position = views[side].radar.get_global_rect().get_center()
			event.pressed = down
			ports[side].push_input(event,true)
		await run(1 if down else 4)
	for side in 2:
		check(views[side].local_map.visible,"chạm bản đồ nhỏ thì mở Bản Đồ, bên %d"%side)

# Trạng thái ngắn của mỗi khung. Lệch quá PATIENCE khung liền là lỗi.
func digest(side:int) -> Dictionary:
	var view = views[side]
	var snapshot = old.snapshot() if side==0 else now.snapshot()
	var box = view.client_dialog
	var field = old.game if side==0 else now.game.field
	return {"hộp":[box.visible,box.current.get("title",""),box.current.get("content",""),str(box.current.get("ok")),str(box.current.get("cancel"))],
		"mất kết nối":view.offline.visible,"màn che":[view.cover.visible,view.in_scene],"hồi sinh":view.revival.visible,
		"câu hỏi":view.message_box.visible,"nhân vật":[snapshot.facing,snapshot.action,snapshot.armed,snapshot.striking,snapshot.owner,snapshot.intent.snapped(Vector2.ONE*0.1)] if old.started else [],
		"map":field.map_id,"mục tiêu":[field.casting.selected,field.relations.target,field.loot.touches.size()],
		"báo":view.hint.text}

func observe():
	var rows := [digest(0),digest(1)]
	# Hai bên lệch nhau tối đa một khung nên chỗ đứng được lệch một bước chân.
	var gap:float = old.game.hero.distance_to(now.game.field.hero)
	for row in rows:
		row["chỗ đứng"] = "" if gap<=STRIDE else "cách nhau %d"%gap
	rows[1]["chỗ đứng"] = ""
	# Màn "tải xong" giữ một giây: bản cũ đếm theo đồng hồ engine, bản mới theo delta mà bài này cho cố định. Máy chậm
	# thì hai bên hết giây ở khung khác nhau, nên chỉ so khi cả hai cùng đã mở hoặc cùng chưa mở nội dung.
	if old.started!=now.opened:
		opening += 1
		check(opening<60,"một bên mở nội dung trễ hơn hẳn: cũ %s, mới %s"%[old.started,now.opened])
		rows[0] = {}
	else:
		opening = 0
	for key in rows[0]:
		if str(rows[0][key])==str(rows[1][key]):
			streaks.erase(key)
			continue
		streaks[key] = streaks.get(key,0)+1
		if streaks[key]==PATIENCE:
			fail("%s: cũ %s, mới %s"%[key,rows[0][key],rows[1][key]])
	for side in 2:
		var box = views[side].client_dialog
		var row := [box.current.get("title",""),box.current.get("content","")] if box.visible else []
		if row and (dialogs[side].is_empty() or dialogs[side].back()!=row):
			dialogs[side].append(row)
		elif not row and dialogs[side] and dialogs[side].back():
			dialogs[side].append([])

func compare_logs():
	check(dialogs[0]==dialogs[1],"thứ tự hộp thoại: cũ %s, mới %s"%dialogs)
	check(old.left==now.left,"thoát game: cũ %s, mới %s"%[old.left,now.left])
	for channel in feeds[0].log.merged(feeds[1].log):
		var rows := feeds.map(func(feed): return feed.log.get(channel,[]))
		if channel in ["vị trí","bước đi"]:
			check(absi(rows[0].size()-rows[1].size())<=maxi(3,rows[0].size()/10),"%s: cũ %d lần, mới %d lần"%[channel,rows[0].size(),rows[1].size()])
			continue
		if channel=="tiếng nút":
			# Bài này gửi chạm thô, không kèm chuột giả lập như điện thoại, nên bản cũ nghe theo con trỏ chuột thì im
			# (KiemTheMobile#300). Mỗi cú chạm đúng một tiếng: thử ở test_press_effect.gd.
			check(rows[1].size()>=rows[0].size(),"tiếng nút: cũ %s, mới %s"%rows)
			continue
		for i in maxi(rows[0].size(),rows[1].size()):
			var pair := rows.map(func(list): return list[i] if i<list.size() else null)
			if not Pair.Tool.same(pair[0],pair[1]):
				fail("kênh %s, dòng %d: cũ %s, mới %s"%[channel,i,pair[0],pair[1]])
				for side in 2:
					print("KÊNH ",channel," ",["cũ","mới"][side]," ",str(rows[side].slice(maxi(0,i-4),i+6)).left(1500))
				break
	var published := [old.probe.rows,now.probe.rows]
	for side in 2:
		published[side] = published[side].map(func(row): return row.slice(0,4))
	check(squeeze(published[0])==squeeze(published[1]),"màn báo cho trang web: cũ %s, mới %s"%published.map(squeeze))

static func squeeze(rows:Array) -> Array:
	var out := []
	for row in rows:
		if out.is_empty() or out.back()!=row:
			out.append(row)
	return out

const NOISE := ["tape","age","elapsed","check_at","now","next","sale_start","last_ms","last_bytes_ms","serial","revision","poll","tick",
	"enemy_elapsed","remaining","last_update","updated","accumulator","time","until","due_at","last_move","last_received","batch_start",
	"item","clock","clock_ms","caret_column","version","deadline","generation"]

static func plain(value):
	if value is AtlasTexture:
		return ["ảnh",value.region]
	if value is Texture2D:
		return ["ảnh",value.get_size()]
	if value is Vector2:
		return value.snapped(Vector2.ONE*0.1)
	if value is float:
		return snappedf(value,0.01)
	if value is Signal or value is Callable:
		return null
	if value is Object:
		return value.get_class()
	return value

# Vùng ba cột tùy chọn của bảng Thiết Lập. Bản cũ cắt cột thứ ba và phải vuốt, bản mới xếp vừa khung (KiemTheMobile#257);
# test_settings_layout.gd đo phần này.
static func options_box(node:Node) -> bool:
	if not node is ScrollContainer:
		return false
	var script:Script = node.get_node("../..").get_script()
	while script and script.resource_path.get_file()!="settings.gd":
		script = script.get_base_script()
	return script!=null

# Bản đồ nhỏ đã dời sang góc phải (KiemTheMobile#309), test_interface_kit.gd đo chỗ mới.
static func moved_map(node:Node) -> bool:
	return node.get_script()!=null and node.get_script().resource_path.get_file()=="radar.gd"

# Dòng xem bot sát mép trên (KiemTheMobile#295, test_spectator_control.gd đo) và lưới Túi Đồ rộng đủ viền cột phải (KiemTheMobile#300, test_bag_window.gd đo).
# Bố cục màn chính theo KiemTheMobile#409: chỗ và cỡ khác bản cũ, đo ở test_interface_kit.gd và test_hud_layout.gd. Chữ, ẩn hiện và số nút vẫn so.
const RELAID := ["/top_functions[","/overlay[","/event_board[","/mini_team[","/mini_chat[","/bottom_bar[","/quick_items[","/ping[","/target_face["]
func relaid(node:Node,where:String) -> bool:
	var ui = views[1]
	# Hai thanh âm lượng ngắn lại để chừa chỗ cho hai ô Rung, Giảm chuyển động (KiemTheMobile#416), test_settings_layout.gd đo.
	if node in [ui.settings.controls[0],ui.settings.controls[1],ui.settings.readouts[0],ui.settings.readouts[1]]:
		return true
	return RELAID.any(func(part): return part in where) or ui.nearby.launch.is_ancestor_of(node) or node in [ui.mount,ui.auto_panel.launch,ui.team.launcher,ui.nearby.launch,
		ui.profile.mode,ui.profile.portrait_hit,ui.profile.modes,ui.resource_bonus.launch,ui.monster_face,
		ui.spectator,ui.bag.scroll]

# Nhân vật chuyển động ở màn chọn và tạo (#214) là node thêm vào role_intro.gd. Gói có nhân vật này thì node đó chạy thay
# hình lật khung của bản cũ, và test_live_role.gd đo hình của nó. Gói không có thì node đó ẩn, phần còn lại so như mọi node.
var moving := false
static func live_role(node:Node) -> Node:
	return node.live if node.get_script() and node.get_script().resource_path.get_file()=="role_intro.gd" else null

# Thông báo đã gộp vào một bảng (KiemTheMobile#405), test_broadcast.gd và test_interface_kit.gd đo bảng mới. Ở đây chỉ so câu mới nhất.
static func notices(node:Node) -> bool:
	return node.get_script()!=null and node.get_script().resource_path.get_file()=="notifications.gd"

static func said(node:Node) -> Array:
	return node.messages.map(func(entry): return entry.node.text.trim_suffix(" x%d"%entry.get("count",0)))

# Bản cũ báo hết thức ăn mỗi 5 giây cả khi tự đánh tắt, bản mới chỉ báo khi đang tự đánh (KiemTheMobile#543). So câu mới nhất
# sau khi bỏ riêng câu này, và bản mới không được có nó lúc tự đánh tắt.
const NO_FOOD := "Không tìm thấy thức ăn!"
static func latest(node:Node) -> String:
	var rows := said(node).filter(func(text): return text!=NO_FOOD)
	return rows.back() if rows else ""

func differences(a:Node,b:Node,where:String,out:Array):
	if notices(a):
		if latest(a)!=latest(b):
			out.append("%s: câu mới nhất, cũ %s, mới %s"%[where,latest(a),latest(b)])
		if now.game.field.combat_indicator()==0 and NO_FOOD in said(b):
			out.append("%s: báo hết thức ăn khi tự đánh tắt"%where)
		return
	if options_box(a) or moved_map(a):
		return
	if b==views[1].team.mini.scroll_body:                            # khung cắt theo dòng của danh sách nhiệm vụ (KiemTheMobile#374)
		b = views[1].team.mini.entries
	var shell := b
	b = unwrap(b)
	var live := live_role(b)
	if live:
		if live.visible!=(moving and b.visible) or live.is_processing()!=live.is_visible_in_tree():
			out.append("%s: nhân vật chuyển động hiện %s, chạy %s, gói có %s"%[where,live.visible,live.is_processing(),moving])
		if moving:
			if a.visible!=b.visible:
				out.append("%s.visible: cũ %s, mới %s"%[where,a.visible,b.visible])
			return
	if out.size()>=6 or a is CanvasItem and not a.visible and not shell.visible:
		return
	# Đang xem bot thì bản mới làm mờ nút thay vì ẩn (KiemTheMobile#295), test_spectator.gd đo.
	if views[1].watch_dim.dimmed(b):
		return
	var names := []
	if a is CanvasItem:
		names.append_array(["visible","modulate"])
	var placed := relaid(b,where)
	if a is Control and not placed:
		names.append_array(["position","size","scale"])
	for key in ["text","disabled","button_pressed","icon","texture","value","max_value","editable","selected","item_count"]:
		if key in a:
			names.append(key)
	if a.get_script():
		for property in b.get_property_list():
			if property.usage&PROPERTY_USAGE_SCRIPT_VARIABLE and property.type in [TYPE_BOOL,TYPE_INT,TYPE_STRING,TYPE_VECTOR2,TYPE_COLOR] and not property.name in NOISE and property.name in a and not (placed and property.type==TYPE_VECTOR2):   # biến client cũ chưa có thì không có gì để so
				names.append(property.name)
	for key in names:
		# Bản mới ẩn hiện cái vỏ, form bên trong luôn hiện.
		var owner := shell if key=="visible" else b
		if str(plain(a.get(key)))!=str(plain(owner.get(key))):
			out.append("%s.%s: cũ %s, mới %s"%[where,key,plain(a.get(key)),plain(owner.get(key))])
	var left := a.get_children(true).filter(func(n): return not n.is_queued_for_deletion() and not n is Popup)
	var right := b.get_children(true).filter(func(n): return not n.is_queued_for_deletion() and not n is Popup)
	right.erase(live)
	# Chữ thưởng đã dời từ lớp trên cùng xuống dưới các cửa sổ (KiemTheMobile#371), test_panel_order.gd đo thứ tự. Nội dung vẫn so ở đây.
	if views[0].gains in left:
		differences(views[0].gains,views[1].gains,where+"/gains",out)
	left.erase(views[0].gains)
	right.erase(views[1].gains)
	# Món vừa nhận đã dời theo, bỏ khung nền và nhanh hơn bản cũ (KiemTheMobile#412), test_events_checks.gd và test_panel_order.gd đo.
	left.erase(views[0].rewards)
	right.erase(views[1].rewards)
	# Nút ngựa dời từ bảng Cài đặt (lớp trên cùng) về vòng kỹ năng (KiemTheMobile#517), test_dojo_places.gd đo thứ tự. Nội dung vẫn so ở đây.
	if views[0].mount in left:
		differences(views[0].mount,views[1].mount,where+"/mount",out)
	left.erase(views[0].mount)
	right.erase(views[1].mount)
	# Bản cũ không có: hướng dẫn người mới (KiemTheMobile#437, test_guide_layer.gd đo), đệm cuối danh sách nhiệm vụ (KiemTheMobile#374), thẻ Tài khoản nhanh (KiemTheMobile#433, test_interface_kit.gd đo), chân dung và hai lối tắt của #409, nút thu gọn nhân vật (KiemTheMobile#429, test_hud_layout.gd đo), số bản (KiemTheMobile#313, test_build_name.gd đo), nút Nhãn mới (KiemTheMobile#335, test_name_plates.gd đo), hai ô Rung, Giảm chuyển động (KiemTheMobile#416, test_settings_layout.gd đo), nền sau bảng Kỹ Năng Sống (KiemTheMobile#492), nút thiết lập kỹ năng, bảng chọn và cách nhắm của tự đánh (KiemTheMobile#509, test_hud_layout.gd đo), chuỗi tân thủ (KiemTheMobile#517, test_dojo.gd đo).
	for extra in [views[1].quick,views[1].build,views[1].settings.build,views[1].settings.plates,views[1].settings.guide,views[1].guide,views[1].hud.portrait,views[1].profile.fold,views[1].team.mini.tail,views[1].watch_bar,views[1].dojo,views[1].dojo_hud,views[1].dojo_rite,views[1].bottom.setup,views[1].auto_panel.launch.menu,views[1].auto_panel.aim]+views[1].bottom.quick.values()+views[1].settings.feels.values():
		right.erase(extra)
	if left.size()!=right.size():
		out.append("%s: cũ %d nút con, mới %d"%[where,left.size(),right.size()])
		return
	for i in left.size():
		var script:Script = right[i].get_script()
		differences(left[i],right[i],where+"/"+(script.resource_path.get_file().get_basename() if script else right[i].get_class())+"[%d]"%i,out)

# Mở Hành Trang thì bản mới ẩn nút lên ngựa, bản cũ để nút đè lên túi (KiemTheMobile#348).
func settle_bag(name:String,apart:=[]):
	await settle(name,["/mount.visible"]+apart)
	check(views[1].bag.visible,"mở túi")
	check(views[0].mount.visible and not views[1].mount.visible,"nút lên ngựa đè Hành Trang")

# Mốc so: chờ hai cây nút giống nhau, tối đa một giây rưỡi, rồi chụp.
# apart: các nút client mới cố ý làm khác bản cũ ở mốc này.
func settle(name:String,apart:=[]):
	label = name
	var out := []
	for i in 30:
		await run()
		out = []
		differences(views[0].layers,views[1].layers,"",out)
		out = out.filter(func(text): return not apart.any(func(part): return part in text.get_slice(":",0)))
		if i>=2 and out.is_empty():
			break
	for text in out:
		fail(text)
	var open := [panels_of(views[0]),panels_of(views[1])]
	check(open[0]==open[1],"bảng đang mở: cũ %s, mới %s"%open)
	if shots:
		await shoot(name)

# Client trước đợt 3b không có các bảng làm sau này, như bảng chọn phái (KiemTheMobile#517): coi như không có node.
class Seen:
	var real
	func _init(view):
		real = view
	func _get(name:StringName):
		return real.get(name) if name in real else {"panel":null}

func nodes_of(view) -> Dictionary:
	var kept = now.ui.state.view
	now.ui.state.view = Seen.new(view)
	var nodes:Dictionary = now.ui.state.collect_nodes()
	now.ui.state.view = kept
	for key in nodes.keys():
		if nodes[key]==null:
			nodes.erase(key)
	check(view==views[0] or nodes.size()==now.ui.state.nodes().size(),"client mới thiếu bảng")
	return nodes

func panels_of(view) -> Array:
	var nodes := nodes_of(view)
	return nodes.keys().filter(func(key): return nodes[key].visible)

func shoot(name:String):
	await RenderingServer.frame_post_draw
	var pair := ports.map(func(port): return port.get_texture().get_image())
	for i in 2:
		pair[i].convert(Image.FORMAT_RGB8)
		pair[i].save_png("%s/%s-%s.png"%[shots,name,["truoc","sau"][i]])
	var raw := pair.map(func(image): return image.get_data())
	var changed := 0
	for i in range(0,raw[0].size(),3):
		if raw[0][i]!=raw[1][i] or raw[0][i+1]!=raw[1][i+1] or raw[0][i+2]!=raw[1][i+2]:
			changed += 1
	pictures.append([name,changed])

# --- Khởi động, không cần gói nội dung ---

func status(data:Dictionary):
	both(func(feed,_view):
		var next := {"phase":"checking","version":"","reason":""}
		next.merge(data,true)
		feed.content.status = next)

func answer(accepted:bool):
	both(func(_feed,view): view.client_dialog.reply(accepted))

func check_startup():
	staged = true
	for network in ["none","carrier","local"]:
		await begin("mạng "+network,func(_feed): pass,network)
		await settle("khoi-dong-mang-"+network)
		if network=="local":
			check(not views[1].client_dialog.visible,"có mạng thì không hỏi")
		else:
			check(views[1].client_dialog.visible,"hỏi về mạng")
			answer(true)
			await run(4)
		await finish()
	await begin("cập nhật")
	status({"phase":"checking"})
	await settle("khoi-dong-kiem-tra")
	status({"phase":"confirm"})
	await settle("khoi-dong-hoi-tai")
	check(views[1].client_dialog.visible,"hỏi trước khi tải")
	answer(true)
	await run(2)
	var meter := {"file":"world.zip","files":2,"complete":1,"done":50,"total":100,"percent":40,"speed":9}
	status({"phase":"loading world","progress":meter})
	await settle("khoi-dong-dang-tai")
	status({"phase":"loading world","pack_retry":{"attempt":2,"limit":5}})
	await settle("khoi-dong-tu-thu-lai")
	status({"phase":"loading world"})
	await settle("khoi-dong-tai-tiep")
	await finish()
	await begin("từ chối tải")
	status({"phase":"confirm"})
	await run(3)
	answer(false)
	status({"phase":"cancelled"})
	await run(4)
	check(now.left==["thoát"],"từ chối thì thoát")
	await finish()
	for reason in ["catalog","missing_pack","pack_exhausted","loading_image","app_update","activation"]:
		await begin("lỗi "+reason)
		status({"phase":"error","reason":reason,"minimum":9,"attempts":6,"hint":"Có bản mới" if reason=="app_update" else ""})
		await settle("loi-"+reason.replace("_","-"))
		answer(true)
		await run(3)
		both(func(_feed,view):
			if view.button.visible:
				view.button.pressed.emit())
		await run(3)
		await finish()
	# Hai lần kiểm liền nhau, mỗi lần hỏi một lần.
	await begin("hỏi hai lần")
	for i in 2:
		status({"phase":"confirm"})
		await run(4)
		answer(true)
		status({"phase":"checking"})
		await run(4)
	await finish()
	staged = false

# --- Phần chơi ---

func region(id:int) -> Dictionary:
	var side := 160
	var mask := PackedByteArray()
	mask.resize(side*side)
	mask.fill(1)
	var zones := PackedByteArray()
	zones.resize(side*side)
	return {"id":id,"side":side,"bounds":[side*20,side*20,side,side],"mask":mask,"zones":zones,
		"markers":{"npc":[[3,"Guide",1000,1000]],"monster":[],"gather":[],"portal":[]}}

func good(db:int,id:int,index:int,count:=1,using:=-1) -> Dictionary:
	return {1:db,2:id,3:using,4:3 if id==SWORD else 0,7:0,9:count,11:index,12:100,13:1 if id==SWORD else -1}

func role(map_id:int) -> Dictionary:
	return {1:ME,2:"QA",3:0,4:1,5:50,7:5000,12:map_id,13:958,14:908,15:2,16:200,17:250,18:50,19:60,20:30,21:40,25:60,41:300,45:1,49:5,50:20,
		27:[good(801,ITEM,0,20),good(803,746,1,5),good(810,183,2),good(811,183,3),good(820,SWORD,5),good(821,SWORD,0,1,3)],
		30:"1|21|-1|-1|-1|-1|-1|-1|-1|-1",28:[{1:1,2:21,3:3,4:0,5:0,6:0},{1:2,2:22,3:1,4:0,5:0,6:0},{1:3,2:1,3:1,4:0,5:0,6:0},{1:4,2:3,3:1,4:0,5:0,6:0}]}

func phase(name:String,extra:={}):
	both(func(feed,_view):
		feed.extra = extra
		feed.connection.phase = name)

# Mở nội dung rồi tới màn đăng nhập.
func open_content():
	if feeds[0].real:
		for i in 900:
			await run()
			if old.started and now.opened:
				break
	else:
		both(func(feed,_view): feed.content.assets = assets)
		status({"phase":"config","version":"9","percent":60})
		await settle("cau-hinh")
		status({"phase":"ready","version":"9"})
		for i in 80:
			await run()
			if old.started and now.opened:
				break
	check(old.started and now.opened,"hai bên mở nội dung")
	await run(3)

func check_login():
	await begin("đăng nhập")
	await open_content()
	await settle("dang-nhap")
	check(form(views[1]).login.is_visible_in_tree(),"màn đăng nhập hiện")
	both(func(_feed,view): form(view).user.text = "nguoichoi01"; form(view).password.text = "matkhau")
	both(func(_feed,view): form(view).sign_in.pressed.emit())
	await run(2)
	for stage in ["login","directory"]:
		phase("authenticating",{"login_wait":stage})
		await settle("cho-"+stage)
	# Sai mật khẩu: chữ đã gõ còn nguyên.
	phase("guest",{"failure":"Sai mật khẩu","failure_title":""})
	await settle("sai-mat-khau")
	check(views[1].client_dialog.visible and form(views[1]).user.text=="nguoichoi01","sai mật khẩu thì báo, giữ chữ đã gõ")
	answer(true)
	await run(2)
	await check_account()
	both(func(_feed,view): form(view).sign_in.pressed.emit())
	await run(2)
	phase("authenticating",{"login_wait":"login"})
	await run(3)
	var servers := [{"title":"Máy chủ đề cử","rows":[]},{"title":"Cụm 1 - 1","rows":[{"id":1,"name":"Một","state":1,"status":"Tốt","message":""}]}]
	var listing := {"servers":servers,"recent":1}
	phase("servers",listing)
	await settle("chon-server")
	# Lỗi tới khi màn không đổi: báo một lần, chọn lại server thì được báo lại.
	for i in 2:
		phase("servers",listing.merged({"failure":"Máy chủ bảo trì"}))
		await run(4)
		check(views[1].client_dialog.visible,"lỗi server lần %d"%i)
		answer(true)
		await run(4)
		check(not views[1].client_dialog.visible,"lỗi server chỉ báo một lần")
		phase("servers",listing)
		both(func(_feed,view): view.servers.choose(1))
		await run(3)
	for stage in ["server","roster","role_list_sent"]:
		phase("authenticating",{"login_wait":stage})
		await settle("cho-"+stage.replace("_","-"))
	phase("roster",{"choices":[{"id":ME,"name":"QA","level":50,"faction":1,"sex":0}]})
	await settle("chon-nhan-vat")
	both(func(_feed,view): form(view).choose_slot(0))
	await run(2)
	both(func(_feed,view): form(view).submit())
	await run(2)
	phase("entering",{"role":ME})
	await settle("dang-vao-game")
	phase("role_error",{"role_error":"Nhân vật đang bị khóa","role_title":"Lỗi"})
	await settle("loi-nhan-vat")
	answer(true)
	await run(3)
	phase("guest")
	await settle("ve-dang-nhap")
	phase("roster",{"choices":[]})
	await run(3)
	both(func(_feed,view): form(view).choose_slot(1))
	await run(2)
	phase("loading_villages")
	await run(3)
	phase("creation",{"villages":[1,2]})
	await settle("tao-nhan-vat")
	both(func(_feed,view): form(view).nickname.text = "ab"; form(view).submit())
	await run(3)
	check(views[1].client_dialog.visible,"tên quá ngắn thì báo")
	answer(true)
	await run(2)
	both(func(_feed,view): form(view).nickname.text = "NguoiChoi"; form(view).submit())
	await run(3)
	phase("creating")
	await settle("dang-tao")
	phase("creation",{"villages":[1,2],"failure":"Tên đã có người dùng","failure_title":"Lỗi"})
	await settle("trung-ten")
	answer(true)
	await run(2)
	phase("resource_error",{"failure":"Thiếu gói bản đồ. Vui lòng liên hệ hỗ trợ."})
	await settle("loi-tai-nguyen")
	answer(true)
	await run(3)
	check(now.left==["thoát"],"lỗi tài nguyên thì thoát")
	await finish()

func check_account():
	var filled := {"user":"nguoichoi00000001","password":"MatKhauDuDai16!","repeat_password":"MatKhauDuDai16!","phone":"0123456789","email":"mau@example.org"}
	both(func(_feed,view): view.access.open("register"))
	await settle("dang-ky")
	both(func(_feed,view): view.access.confirm())
	await settle("dang-ky-thieu")
	answer(true)
	await run(2)
	both(func(_feed,view):
		for key in filled:
			view.access.entries[key].text = filled[key]
		view.access.confirm())
	await settle("dang-ky-xac-nhan")
	var letters := ""
	var shown:Dictionary = {}
	for side in 2:
		var book = old.flow.access if side==0 else now.flow.book.access
		# Đổi sang mã mới để biết đáp án, như bấm "đổi mã".
		seed(ticks)
		book.renew()
		letters = book.expected
		views[side].access.entries.answer.text = book.expected
		views[side].access.confirm()
	check(not letters.is_empty(),"có mã xác nhận tại chỗ")
	await run(3)
	await settle("dang-ky-dang-gui")
	for feed in feeds:
		feed.answered.emit({"code":-1,"message":"Tài khoản đã tồn tại"})
	await settle("dang-ky-bi-tu-choi")
	check(views[1].client_dialog.visible,"server từ chối thì báo")
	answer(true)
	await run(2)
	both(func(_feed,view): view.access.cancel())
	await settle("dang-ky-dong")

# Vào map: server nhận nhân vật, client tải map rồi mới hiện cảnh.
func enter(map_id:int,name:String):
	var bytes := Proto.encode("role_data",role(map_id))
	both(func(feed,_view):
		var driver = feed.connection.driver
		driver.role_id = ME
		driver.role_name = "QA"
		driver.character = Proto.decode("role_data",bytes)
		driver.character[56] = {1:{1:1,2:5,3:50}}
		driver.preferences.load_role("")
		driver.map_id = map_id
		driver.spawn = Vector2(958,908)
		driver.active = true
		feed.region = region(map_id)
		feed.extra = {})
	both(func(feed,_view): feed.connection.phase = "loading_region")
	both(func(feed,_view): feed.load_pending())
	await wait_scene(name)

func wait_scene(name:String):
	var covered := 0
	for i in 600:
		await run()
		covered += int(views[1].cover.visible)
		if feeds.all(func(feed): return feed.connection.phase=="playing") and not views[0].cover.visible and not views[1].cover.visible:
			break
	check(covered>3,"màn che hiện lúc vào map")
	check(not views[0].cover.visible and not views[1].cover.visible,"cảnh mở")
	await run(12)
	await settle(name)

func wire() -> Array:
	var path:String = (get_script() as Script).resource_path.get_base_dir().path_join("reference/spectator-wire.jsonl")
	var rows := []
	for line in FileAccess.get_file_as_string(path).split("\n",false):
		var row:Dictionary = JSON.parse_string(line)
		if row.kind=="S" and int(row.cmd)!=123:
			rows.append(Frames.frame(int(row.cmd),row.hex.hex_decode()))
	return rows

func send(bytes:PackedByteArray):
	both(func(feed,_view): feed.connection.driver.ingest(bytes))

func extra(data:Dictionary):
	both(func(feed,_view): feed.extra = data)

# Tin chỉ có trong một khung.
func once(data:Dictionary):
	extra(data)
	await run()
	extra({})

func hide_all():
	both(func(_feed,view):
		var nodes := nodes_of(view)
		for key in nodes:
			if key=="local_map":
				view.local_map.dismiss()
			elif key!="world_map":
				nodes[key].hide())
	await run(2)

func each_event(rows:Array):
	both(func(_feed,view): view.events.append_array(rows.duplicate(true)))
	await run(2)

func check_play():
	await begin("vào game")
	await open_content()
	await enter(35,"trong-game")
	for bytes in wire():
		send(bytes)
		await run()
	await run(20)
	await settle("quanh-day")
	# Gói thật có vẽ hình tốn hơn 3 GB cho hai client, nên chạy được từng chặng một.
	var wanted := OS.get_environment("KTM_APP_STEPS")
	var steps := {"cham":check_fingers,"bang":check_panels,"danh":check_fight,"hop":check_dialogs,"doi-map":check_change_map,
		"hoi-sinh":check_death,"mat-mang":check_lost}
	for name in steps:
		if not wanted or name in wanted.split(","):
			await steps[name].call()
	await finish()

func check_fingers():
	label = "đi lại"
	var size := Vector2(VIEW)
	await tap(size*0.5+Vector2(150,-60),25)
	await tap(size*0.5+Vector2(-120,40),25)
	var stick := Vector2(150,size.y-130)
	press(stick,true,3)
	for i in 12:
		drag(stick+Vector2(10*i,-4*i),3)
		await run()
	label = "hai ngón"
	# Đang giữ cần điều khiển, ngón thứ hai bấm nút kỹ năng rồi chạm cảnh.
	press_skill(1,true,1)
	await run(3)
	press_skill(1,false,1)
	await run(3)
	press(size*0.5+Vector2(60,-90),true,2)
	await run(2)
	press(size*0.5+Vector2(60,-90),false,2)
	await run(2)
	check(now.snapshot().owner==3 and old.snapshot().owner==3,"ngón đầu vẫn giữ cần")
	press(stick+Vector2(110,-44),false,3)
	await run(8)
	check(now.snapshot().owner==-1,"nhả ngón đầu thì dừng")
	label = "mất focus khi đang kéo"
	press(stick,true,3)
	for i in 5:
		drag(stick+Vector2(0,-12*i),3)
		await run()
	for client in [old,now]:
		client.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await run(5)
	press(stick,false,3)
	await run(5)
	label = "nút kỹ năng"
	for slot in [0,1]:                                         # ô 2 trống: bản mới ẩn ô trống (KiemTheMobile#509)
		press_skill(slot,true)
		await run()
		press_skill(slot,false)
		await run(8)
	# Nhấn nút kỹ năng, trượt ra ngoài rồi nhả: không ra chiêu.
	press_skill(1,true)
	await run(2)
	press(size*0.5,false)
	await run(8)

# Nút kỹ năng của hai client nằm khác chỗ (KiemTheMobile#409), nên mỗi bên chạm vào nút của mình.
func press_skill(slot:int,down:bool,index:=0):
	for side in 2:
		var spot:Vector2 = views[side].hud.skill_bar.cells[slot][0]
		check(views[side].quick_at(spot)==slot,"không thấy nút kỹ năng %d, bên %d"%[slot,side])
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = spot
		event.pressed = down
		ports[side].push_input(event,true)

# Bản mới bọc form trong ui/account/entry.gd.
static func unwrap(node:Node) -> Node:
	var script:Script = node.get_script()
	return node.form if script and script.resource_path.get_file()=="entry.gd" else node

static func form(view) -> Node:
	return unwrap(view.form)

func center(control:Control) -> Vector2:
	return control.get_global_rect().get_center()

func check_panels():
	label = "bảng"
	# Giữ nút kỹ năng ở phần trước mở bảng đổi chiêu.
	await hide_all()
	both(func(_feed,view): view.bottom.select(true,true))
	await run(2)
	both(func(_feed,view): view.bottom.request_bag())
	await settle_bag("tui-do")
	# Nhấn trên bảng rồi kéo ra ngoài và nhả ở cảnh.
	label = "nhấn trên bảng kéo ra ngoài"
	var size := Vector2(VIEW)
	var inside := center(views[1].bag)
	press(inside,true)
	await run(2)
	for i in 6:
		drag(inside.lerp(Vector2(40,size.y*0.5),i/5.0))
		await run()
	press(Vector2(40,size.y*0.5),false)
	await run(6)
	check(views[1].bag.visible,"kéo ra ngoài thì bảng còn mở")
	# Ngón còn giữ cần khi bảng mở: nhả ra vẫn phải dừng.
	await hide_all()
	both(func(_feed,view): view.bottom.select(false,true))
	await run(2)
	label = "bảng mở khi đang giữ cần"
	var stick := Vector2(150,size.y-130)
	press(stick,true,2)
	for i in 6:
		drag(stick+Vector2(12*i,0),2)
		await run()
	both(func(_feed,view): view.settings.show(); view.events.append({"op":"settings"}))
	await run(3)
	press(size*0.5,true,4)
	await run(2)
	press(size*0.5,false,4)
	press(stick+Vector2(60,0),false,2)
	await run(5)
	check(now.snapshot().owner==-1 and old.snapshot().owner==-1,"nhả cần khi bảng đang mở")
	await settle("thiet-lap")
	both(func(_feed,view): view.events.append({"op":"confirm_quit"}))
	await settle("hoi-thoat")
	check(views[1].client_dialog.visible,"thoát thì hỏi lại")
	answer(false)
	await run(2)
	await hide_all()
	await check_map()
	await each_event([{"op":"profile"}])
	await settle("nhan-vat")
	await hide_all()
	await each_event([{"op":"tree","action":"open","index":0}])
	await settle("ky-nang")
	await hide_all()
	# Quà tải bản đồ: có tiến độ, rồi server báo xong và game đóng bảng.
	await once({"bonus_updates":[{1:false,2:[{1:ITEM,2:1}]}]})
	await settle("qua-ban-do")
	check(views[1].resource_bonus.box.visible,"mở bảng quà")
	both(func(_feed,view):
		var next:Dictionary = view.resource_bonus.state.next()
		if next:
			view.events.append(next))
	await run(20)
	await settle("qua-ban-do-xong")
	await once({"bonus_updates":[null]})
	await run(3)
	check(not views[1].resource_bonus.box.visible,"server lấy lại thì đóng bảng quà")
	label = "thoại và báo"
	for row in [{"op":"voice_begin"},{"op":"voice_send","to":0,"channel":1},{"op":"voice_download","id":"x"}]:
		await each_event([row])
		await run(4)
	await once({"tip":"Mẹo","portal_error":"Chưa đủ cấp"})
	await settle("bao-nhanh")
	await each_event([{"op":"mount"},{"op":"chat","channel":1,"to":0,"content":"xin chào"},{"op":"lock_move"},{"op":"lock_move"}])
	await run(3)

func check_map():
	label = "bản đồ"
	await tap_radar()
	await settle("ban-do")
	both(func(_feed,view): view.local_map.change_tab())
	await run(20)
	await settle("ban-do-the-gioi")
	both(func(_feed,view): view.local_map.dismiss())
	await run(3)

func check_fight():
	label = "đánh"
	await hide_all()
	both(func(_feed,view): view.bottom.select(false,true))
	for field in [old.game,now.game.field]:
		field.interrupt_activity()
		field.hero = Vector2(960,960)
	send(Frames.frame(131,Direct.write("item_delta",[0,1,820,3,0,1,-1,0])))
	await run(5)
	var answers := [Frames.frame(45009,"081310be07188c07".hex_decode()),Frames.frame(45010,Proto.encode("g2_c_use_skill",{1:ME,2:4,3:1,4:960,5:960}))]
	for i in 4:
		press_skill(0,true)
		await run()
		press_skill(0,false)
		await run()
		for bytes in answers:
			send(bytes)
		await run(3)
	if shots:
		await shoot("dang-danh")
	await run(20)
	await settle("danh-xong")
	check(feeds[1].log.get("lệnh",[]).any(func(row): return row[0]=="cast"),"có ra chiêu")

# Ba hộp thoại chờ nhau: gói lỗi, nhắc bản cũ, hỏi thoát.
func check_dialogs():
	both(func(feed,_view): feed.serial = 7)
	await settle("goi-loi")
	check(views[1].client_dialog.visible,"gói hình lỗi thì hỏi")
	both(func(feed,_view): feed.warning = "Hãy cập nhật ứng dụng.")
	await run(4)
	answer(true)
	await run(4)
	await settle("nhac-ban-cu")
	check("cập nhật" in views[1].client_dialog.current.get("content",""),"nhắc bản cũ sau khi trả lời")
	answer(true)
	await run(3)
	# Bản cũ chỉ đóng hộp. Unity thoát game, client mới làm theo Unity.
	check(old.left.is_empty() and now.left==["thoát"] and not views[1].client_dialog.visible,"đồng ý lời nhắc bản cũ thì thoát game: %s"%[now.left])
	now.left.clear()
	await run(3)
	# Server hỏi khi đang chơi.
	await once({"prompt":{2:2,4:"Đồng ý không?",5:[]}})
	await settle("cau-hoi-server")
	both(func(_feed,view): view.message_box.hide())
	await run(3)

func check_change_map():
	label = "đổi map"
	both(func(feed,_view):
		var driver = feed.connection.driver
		driver.map_id = NEXT_MAP
		driver.character[12] = NEXT_MAP
		driver.spawn = Vector2(1400,1500)
		feed.region = region(NEXT_MAP)
		driver.transfer = true)
	await run(2)
	await wait_scene("sau-doi-map")
	# Map lỗi, đang tự thử lại, rồi tải được.
	label = "map tự thử lại"
	phase("loading_region",{"loading":{"name":"","percent":10,"actors":false,"message":"Tải lại lần 1","retry_title":"Lỗi bản đồ"}})
	await run(3)
	check(views[1].client_dialog.visible,"map lỗi thì báo")
	extra({"loading":{"name":"","percent":10,"actors":false,"message":"Tải lại lần 2","retry_title":"Lỗi bản đồ"}})
	await settle("map-thu-lai")
	extra({"loading":{"name":"","percent":30,"actors":false}})
	await run(3)
	check(not views[1].client_dialog.visible,"tải tiếp được thì đóng")
	both(func(feed,_view):
		feed.pending = feed.region if not feed.real else feed.pending
		feed.extra = {})
	if feeds[0].real:
		both(func(feed,_view): feed.load_pending())
	else:
		phase("playing")
	await wait_scene("vao-lai-map")

func check_death():
	label = "hồi sinh"
	both(func(feed,_view): feed.connection.driver.character[16] = 0)
	await settle("het-mau")
	check(views[1].revival.visible,"hết máu thì hiện bảng")
	await once({"revival":{"message":"Bị thương","allowed":true}})
	await settle("hoi-sinh")
	both(func(_feed,view): view.revival.choose(1))
	await run(3)
	both(func(feed,_view): feed.connection.driver.character[16] = 200)
	await once({"revival":{"close":true}})
	await settle("song-lai")
	check(not views[1].revival.visible,"sống lại thì đóng")

# Bản cũ để HUD về cấp 1 và ẩn bản đồ nhỏ khi mất kết nối. Client mới giữ số liệu cuối như Unity.
const KEPT := ["radar[0]","overlay[1]"]

func check_lost():
	label = "mất kết nối"
	await each_event([{"op":"settings"}])
	var level:int = views[1].hud.meters.level
	phase("disconnected")
	await settle("mat-ket-noi",KEPT)
	check(views[1].hud.meters.connected and views[1].hud.meters.level==level and views[1].radar.visible,"mất kết nối thì giữ HUD")
	both(func(_feed,view): view.offline.events.append({"op":"reconnect"}))
	await run(4)
	await settle("ket-noi-bi-tu-choi",KEPT)
	check(views[1].offline.visible,"server từ chối ngay thì bảng hiện lại")
	both(func(_feed,view): view.offline.events.append({"op":"reconnect"}))
	await run()
	phase("reconnecting")
	await settle("dang-ket-noi-lai",KEPT)
	phase("lost",{"failure":"Mất kết nối"})
	await settle("mat-han")
	check(form(views[1]).login.is_visible_in_tree(),"mất hẳn thì về màn đăng nhập")

func check_watch():
	await begin("khán giả",func(feed): feed.request = {"route":"/bot","ticket":"ve"})
	await open_content()
	var watch := {"name":"Bot","ended":"","detail":"","rejoining":false,"loading":{},"attributes":{},"grip":0,"note":""}
	for i in range(1,17):
		watch.attributes[i] = 4+i
	watch.attributes[17] = {}
	for frames in [0,1200,4300]:
		phase("entering",{"spectator":watch.merged({"loading":{"frames":frames,"bytes":frames*900}},true)})
		await run(3)
	await settle("khan-gia-dang-nap")
	check(views[1].client_dialog.visible,"báo tiến độ nạp")
	both(func(feed,_view): feed.connection.driver.spectating = true)
	await enter(35,"khan-gia-vao")
	extra({"spectator":watch})
	for bytes in wire():
		send(bytes)
		await run()
	await settle("khan-gia")
	await tap(Vector2(VIEW)*0.6)
	both(func(_feed,view): view.bottom.select(true,true))
	await run(2)
	both(func(_feed,view): view.bottom.request_bag())
	# Nút nạp bạc và nút đổi bộ nay mờ đi thay vì ẩn nên dòng tiền chừa chỗ cho nút (KiemTheMobile#295).
	await settle_bag("khan-gia-tui-do",["/HBoxContainer[8]","/HBoxContainer[9]"])
	await hide_all()
	for row in [{"op":"profile"},{"op":"tree","action":"open","index":0},{"op":"settings"},{"op":"mount"},{"op":"chat","channel":1,"to":0,"content":"x"}]:
		await each_event([row])
		await settle("khan-gia-"+row.op,["/role_window[0]/TextureRect[1]/Control[3]/Control[0]/TextureRect[0].visible"])
		await hide_all()
	extra({"spectator":watch.merged({"ended":"Bot đã dừng","detail":"Bảo trì"},true)})
	await settle("khan-gia-ket-thuc")
	check(views[1].client_dialog.visible,"kết thúc thì báo")
	answer(true)
	await run(3)
	now.probe.rows.back()[4].erase("spectatorControl")
	check(old.probe.rows.back()[4]==now.probe.rows.back()[4],"báo cáo khán giả: cũ %s, mới %s"%[old.probe.rows.back()[4],now.probe.rows.back()[4]])
	check(feeds[1].log.get("lệnh",[]).size()==1,"khán giả không gửi lệnh nào: %s"%[feeds[1].log.get("lệnh",[])])
	await finish()

# Log QA mà scripts/tablet_smoke.py chờ. print() không đọc lại được, nên chỉ kiểm chỗ nối và tên dòng.
func check_trace():
	label = "log QA"
	var source := FileAccess.get_file_as_string("res://src/ui/panel_trace.gd")
	var wanted := RegEx.create_from_string("\"(QA_[A-Z]+)_(OPEN|CLOSED|SCROLLED)\"")
	var path:String = (get_script() as Script).resource_path.get_base_dir().path_join("tablet_smoke.py")
	var count := 0
	for found in wanted.search_all(FileAccess.get_file_as_string(path)):
		if found.get_string(1) in ["QA_CHAT","QA_PROFILE","QA_PICKER"]:
			count += 1
			check("\"%s"%found.get_string(1) in source and "_%s"%found.get_string(2) in source,"thiếu dòng "+found.get_string())
	check(count==7,"tablet_smoke.py chờ 7 dòng, thấy %d"%count)
	var ui = preload("res://src/ui/module.gd").make()
	root.add_child(ui)
	var view = ui.state.view
	var before:int = view.chat.panel.visibility_changed.get_connections().size()
	ui.trace_panels()
	check(view.chat.panel.visibility_changed.get_connections().size()==before+1,"nối bảng chat")
	for panel in [view.chat.panel,view.profile.panel,view.profile.picker]:
		panel.show()
		panel.hide()
	ui.free()

func start():
	root.size = VIEW
	var base := ProjectSettings.globalize_path("res://../out/http/v2")
	var only := OS.get_environment("KTM_APP_ONLY")
	var parts := {"log":check_trace,"khoi-dong":check_startup}
	if FileAccess.file_exists(base+"/world.zip"):
		var loader := Loader.new()
		# Dùng gói thật thì mỗi client tự mở lấy, không giữ thêm một bản ở đây.
		if not origin:
			assets = await loader.load_set(base+"/world.zip",base+"/actors.zip",{"percent":0})
		var catalog:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"/catalog.json"))
		images = FirstScreen.read_pack(base+"/intro.zip",catalog.packs.intro)
		assets.intro = catalog.packs.intro
		var pack := ZIPReader.new()
		if pack.open(base+"/intro.zip")==OK:
			moving = pack.file_exists("role_intro_live_0.json")
			pack.close()
		var store := preload("res://src/infra/content/cache_store.gd").new()
		if not store.verified(store.path(assets.intro),assets.intro):
			DirAccess.copy_absolute(base+"/intro.zip",store.path(assets.intro))
		parts.merge({"dang-nhap":check_login,"choi":check_play,"khan-gia":check_watch})
	else:
		print("SKIP phần chơi: không có out/http/v2/world.zip")
	for name in parts:
		if not only or name in only.split(","):
			await parts[name].call()
			print("OK " if problems.is_empty() else "LỆCH ",name," sau ",ticks," khung")
	for row in pictures:
		print("ẢNH ",row[0]," khác ",row[1]," điểm")
	for text in problems:
		printerr("SCRIPT ERROR: client: ",text.left(1200))
	if problems.is_empty():
		print("PASS client_app cho cùng kết quả với main.gd cũ, %d khung"%ticks)
	quit(1 if problems else 0)
