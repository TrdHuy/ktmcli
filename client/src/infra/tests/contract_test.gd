extends RefCounted

const Infra = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
const Content = preload("../content/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

# Server giả: nhớ lệnh đã nhận, vào game ngay khi chọn nhân vật.
class FakeConnection extends Infra.Connection:
	var frame := Data.Frame.new()
	var sent := []
	func poll() -> Data.Frame:
		frame.events = Data.Events.new()
		return frame
	func send(command: Infra.Command) -> void:
		var grip:Data.Watch.Grip = frame.watch.grip
		if frame.watch.active and command.op=="control_take" and grip==Data.Watch.Grip.BOT:
			frame.watch.grip = Data.Watch.Grip.ASKING
		elif command.op=="control_return" and grip in [Data.Watch.Grip.ASKING,Data.Watch.Grip.MINE]:
			frame.watch.grip = Data.Watch.Grip.RETURNING
		elif frame.phase=="playing" and (not frame.watch.active or grip==Data.Watch.Grip.MINE) and command.op in Infra.Command.PLAY:
			sent.append(command)
	func enter(command: Infra.Command) -> String:
		if command.op=="forget_account":
			frame.link.saved = frame.link.saved.filter(func(row): return row.user!=command.data.user)
		elif command.op=="login_saved" and not frame.watch.active:
			var ready:bool = frame.link.saved.any(func(row): return row.user==command.data.user and row.ready)
			frame.phase = "servers" if ready else "guest"
			frame.link.failure = "" if ready else "Hãy nhập lại mật khẩu."
		elif not frame.watch.active:
			frame.phase = {"login":"servers","server":"roster","select":"playing"}.get(command.op,frame.phase)
		return frame.phase
	func account(_action: String, _fields: Dictionary) -> Dictionary:
		return {}
	func watch(route: String, _ticket: String) -> void:
		frame.watch.active = not route.is_empty()
		frame.phase = "entering"

class FakeContent extends Infra.Content:
	func start(_origin: String, _app_version: int) -> void: pass
	func answer(_accepted: bool) -> bool: return false
	func take_assets() -> Data.Assets: return Data.Assets.new()
	func art(kind: Infra.Content.Art, app_version := 0) -> Dictionary:
		return {"role_intro_first.png":null} if kind!=Infra.Content.Art.FIRST or app_version>0 else {}
	func release_art(_kind: Infra.Content.Art) -> void: pass
	func take_region() -> Dictionary: return {}
	func plan_entrance(_plan: Dictionary) -> void: pass
	func tiles(want: Infra.Tiles) -> Dictionary:
		var out := {}
		for id in want.ids:
			out[id] = null
		return out
	func load_job(job: Infra.Job) -> Dictionary: return {"kind":job.kind}
	func cancel_bonus() -> void: pass
	func release_world() -> void: pass
	func failed_pack() -> int: return 0
	func retry_pack(_serial: int) -> void: pass
	func take_version_warning() -> String: return ""

class FakeSound extends Infra.Sound:
	func mix(_state: Dictionary, _muted: bool) -> void: pass
	func music(_delta: float, _level: int) -> void: pass
	var played := []
	func play(sound: String, level: int) -> void: played.append([sound,level])
	var clips := []
	func voice(command: Infra.Command) -> String:
		if command.op!="voice_begin":
			return ""
		clips.append({"ready":false})
		return "Không có micro"
	func take_recording() -> Dictionary: return clips.pop_front() if clips else {}

class FakeDevice extends Infra.Device:
	var feel := []
	func launch() -> Infra.Launch:
		var result := Infra.Launch.new()
		if feel:
			result.vibration = feel[0]
			result.calm = feel[1]
		return result
	func save_feel(vibration: bool, calm: bool) -> void: feel = [vibration,calm]
	func saved_account() -> Dictionary: return {}
	func margin(_width: float) -> float: return 0.0
	var buzzed := []
	func vibrate(milliseconds: int) -> void: buzzed.append(milliseconds)
	func toggle_trial() -> void: pass
	func trial() -> Dictionary: return {"actors":0,"window":[]}
	func frame_drawn() -> void: pass
	func mark(_step: String, _detail: Variant) -> void: pass
	func observe_due(_login_visible: bool) -> bool: return false
	func observe(_state: Infra.Observation) -> void: pass

class FakeInfra extends Infra.Infra:
	var link := FakeConnection.new()
	var packs := FakeContent.new()
	var speaker := FakeSound.new()
	var machine := FakeDevice.new()
	func connection() -> Infra.Connection: return link
	func content() -> Infra.Content: return packs
	func sound() -> Infra.Sound: return speaker
	func device() -> Infra.Device: return machine

func command(op:String,data:={}) -> Infra.Command:
	var result := Infra.Command.new()
	result.op = op
	result.data = data
	return result

func run():
	var infra := FakeInfra.new()
	var link:Infra.Connection = infra.connection()
	check(link==infra.connection(),"connection() phải trả cùng một đối tượng")
	check(link.poll().phase=="guest","mở game ở phase guest")
	link.send(command("mount"))
	check(infra.link.sent.is_empty(),"chưa vào game thì không gửi lệnh nào")
	infra.link.frame.link.saved = [{"user":"a","ready":true},{"user":"b","ready":false}]
	check(link.enter(command("login_saved",{"user":"b"}))=="guest" and link.poll().link.failure!="","máy không giữ mật khẩu thì báo lỗi, không đứng chờ")
	check(link.enter(command("login_saved",{"user":"a"}))=="servers" and link.poll().link.failure=="","đăng nhập bằng tài khoản đã nhớ")
	link.enter(command("back_login"))
	link.enter(command("forget_account",{"user":"a"}))
	check(link.poll().link.saved.map(func(row): return row.user)==["b"],"chỉ xóa đúng tài khoản được chọn")
	check(link.poll().link.saved.all(func(row): return not row.has("password")),"danh sách không kèm mật khẩu")
	infra.link.frame.phase = "guest"
	check(link.enter(command("login",{"user":"a","password":"b","remember":false}))=="servers","enter trả phase mới")
	link.enter(command("server",{"id":1}))
	link.enter(command("select",{"index":0}))
	link.send(command("mount"))
	check(infra.link.sent.size()==1,"trong game thì gửi lệnh")
	var spectator := FakeInfra.new()
	spectator.connection().watch("/bot","ve")
	spectator.connection().enter(command("login"))
	spectator.link.frame.phase = "playing"
	spectator.connection().send(command("mount"))
	check(spectator.link.sent.is_empty(),"đang xem bot thì không gửi lệnh nào")
	# Xin, được giao rồi trả: chỉ lúc MINE mới có lệnh tới server.
	var watch:Data.Watch = spectator.link.frame.watch
	check(watch.grip==Data.Watch.Grip.NONE,"chưa biết có điều khiển được không thì không hiện nút")
	for step in [[Data.Watch.Grip.BOT,0],[Data.Watch.Grip.ASKING,0],[Data.Watch.Grip.OTHER,0],[Data.Watch.Grip.MINE,1],
			[Data.Watch.Grip.RETURNING,0]]:
		watch.grip = step[0]
		spectator.link.sent.clear()
		spectator.connection().send(command("mount"))
		check(spectator.link.sent.size()==step[1],"grip %d: chỉ người đang điều khiển mới gửi được lệnh"%step[0])
	watch.grip = Data.Watch.Grip.BOT
	spectator.connection().send(command("control_take"))
	check(watch.grip==Data.Watch.Grip.ASKING,"bấm Điều khiển thì chờ bot dừng tay")
	spectator.connection().send(command("control_return"))
	check(watch.grip==Data.Watch.Grip.RETURNING and watch.active,"trả lại cho bot thì vẫn ở kênh xem")
	# Một op chỉ thuộc một nhóm. Thiết bị, nội dung và âm thanh dùng cùng cách gọi.
	for op in Infra.Command.PLAY:
		check(not Infra.Command.ENTRY.has(op) and not Infra.Command.VOICE.has(op) and not Infra.Command.WATCH.has(op),"op %s thuộc hai nhóm"%op)
	var want := Infra.Tiles.new()
	want.ids = [3,4]
	check(infra.content().tiles(want).size()==2,"tiles trả ảnh theo mã ô")
	check(infra.content().art(Infra.Content.Art.FIRST,3).size()==1,"ảnh màn đầu có trước start(), chỉ cần phiên bản ứng dụng")
	check(infra.content().art(Infra.Content.Art.LOGIN).size()==1,"ảnh màn khác không cần phiên bản")
	check(infra.sound().take_recording().is_empty(),"chưa ghi âm thì không có tin")
	check(not infra.sound().voice(command("voice_begin")).is_empty(),"không có micro thì trả câu báo")
	check(infra.sound().take_recording()=={"ready":false},"không ghi được cũng ra một tin")
	check(infra.sound().take_recording().is_empty(),"mỗi tin chỉ đọc được một lần")
	infra.sound().play("jade_click",60)
	check(infra.speaker.played==[["jade_click",60]],"âm giao diện phát theo tên và mức âm")
	infra.device().vibrate(12)
	check(infra.machine.buzzed==[12],"rung theo số mili giây")
	check(infra.device().launch().vibration and not infra.device().launch().calm,"chưa lưu gì thì bật rung, không giảm chuyển động")
	infra.device().save_feel(false,true)
	check(not infra.device().launch().vibration and infra.device().launch().calm,"lần mở sau đọc lại đúng hai cài đặt đã lưu")
	check(not Infra.Command.PLAY.has("save_feel") and not Infra.Command.ENTRY.has("save_feel"),"save_feel không phải lệnh gửi server")
	check(infra.device().launch().watch_route.is_empty(),"không có route thì chơi bình thường")
	infra.free()
	spectator.free()
	check(not want.bare and not want.bare_shown,"mặc định là ô nền thường, còn cây")
	check(Infra.Job.SCENERY==Content.MapLayers.KEYS,"kết quả SCENERY của infra và content ghi khác nhau")
	return problems
