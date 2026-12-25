extends RefCounted

const Infra = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

# Server giả: nhớ lệnh đã nhận, vào game ngay khi chọn nhân vật.
class FakeConnection extends Infra.Connection:
	var frame := Data.Frame.new()
	var sent := []
	func poll(_watched_quest: int) -> Data.Frame:
		frame.events = Data.Events.new()
		return frame
	func send(command: Infra.Command) -> void:
		if frame.phase=="playing" and not frame.watch.active and command.op in Infra.Command.PLAY:
			sent.append(command)
	func enter(command: Infra.Command) -> String:
		if not frame.watch.active:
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
	func art(_kind: Infra.Content.Art) -> Dictionary: return {}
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
	func click(_level: int) -> void: pass
	func voice(_command: Infra.Command) -> String: return ""
	func take_recording() -> Dictionary: return {}

class FakeDevice extends Infra.Device:
	func launch() -> Infra.Launch: return Infra.Launch.new()
	func saved_account() -> Dictionary: return {}
	func margin(_width: float) -> float: return 0.0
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
	check(link.poll(0).phase=="guest","mở game ở phase guest")
	link.send(command("mount"))
	check(infra.link.sent.is_empty(),"chưa vào game thì không gửi lệnh nào")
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
	# Một op chỉ thuộc một nhóm. Thiết bị, nội dung và âm thanh dùng cùng cách gọi.
	for op in Infra.Command.PLAY:
		check(not Infra.Command.ENTRY.has(op) and not Infra.Command.VOICE.has(op),"op %s thuộc hai nhóm"%op)
	var want := Infra.Tiles.new()
	want.ids = [3,4]
	check(infra.content().tiles(want).size()==2,"tiles trả ảnh theo mã ô")
	check(infra.device().launch().watch_route.is_empty(),"không có route thì chơi bình thường")
	infra.free()
	spectator.free()
	return problems
