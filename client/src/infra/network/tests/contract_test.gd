extends RefCounted

# Bản giả: một phiên đi từ đăng nhập tới lúc vào map.
const Network = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeTrace extends Network.Trace:
	var lines := []
	var flow := 0
	func boot(_query: String) -> void: pass
	func enabled() -> bool: return true
	func journey() -> int: return flow
	func begin(kind: String) -> void:
		flow += 1
		lines.append(kind)
	func ensure_enter() -> void:
		if lines.is_empty() or lines[-1]!="enter_game":
			begin("enter_game")
	func loading(_map_id: int) -> void: pass
	func mark(stage: String) -> void: lines.append(stage)
	func finish(_result: String) -> void: flow = 0
	func prepared_boot(_journey: int, _measure: Dictionary) -> void: pass
	func prepared_region(_journey: int, _measure: Dictionary) -> void: pass
	func resources(_measure: Dictionary) -> void: pass
	func blocked(_reason: String) -> void: pass
	func reveal(_hero: Vector2) -> void: pass
	func moved(_hero: Vector2) -> void: pass

class FakeSpeech extends Network.Speech:
	var opened := false
	func open(active: bool) -> void: opened = active
	func send(_to: String, _channel: int, audio: PackedByteArray) -> String:
		return "Gửi tin nhắn thành công!" if opened and audio else ""
	func receive(_id: String) -> Dictionary: return {"audio":PackedByteArray([1])} if opened else {}

class FakeGateway extends Network.Gateway:
	var now := "guest"
	var tips := ["chào"]
	var login := []
	var log := FakeTrace.new()
	var talk := FakeSpeech.new()
	func trace() -> Network.Trace: return log
	func speech() -> Network.Speech: return talk
	func address() -> String: return "http://127.0.0.1/"
	func set_device(_id: String) -> void: pass
	func set_release(_app_version: int, _content_version: String) -> void: pass
	func bind_names(_titles: Dictionary, _items: Dictionary) -> void: pass
	func phase() -> String: return now
	func spectating() -> bool: return false
	func snapshot() -> Dictionary:
		var tip:String = tips.pop_front() if tips else ""
		return {"phase":now,"tip":tip}
	func character() -> Dictionary: return {1:7}
	func perform(op: String, data: Dictionary) -> void:
		match op:
			"login":
				login = [data.user,data.password]
				now = "roster"
			"select": now = "loading_region"
	func account_request(_action: String, _fields: Dictionary) -> Dictionary: return {}
	func take_switch() -> bool: return false
	func take_login() -> Array:
		var row := login
		login = []
		return row
	func take_version_warning() -> String: return ""
	func pending_map() -> int: return 35 if now=="loading_region" else 0
	func spawn() -> Vector2: return Vector2(960,960)
	func finish_region(loaded: bool, _missing := false, _message := "", _title := "") -> void:
		if pending_map():
			now = "playing" if loaded else "lost"
	func abandon_region(_message: String) -> void: now = "resource_error"
	func item_rolls(_rows: Array) -> Dictionary: return {}

func run():
	var gate := FakeGateway.new()
	check(gate.phase()=="guest" and gate.pending_map()==0,"chưa đăng nhập thì không chờ map nào")
	check(gate.snapshot().tip=="chào" and gate.snapshot().tip=="","tin trong bảng chỉ đọc được một lần")
	gate.perform("login",{"user":"a","password":"b"})
	check(gate.take_login()==["a","b"] and gate.take_login().is_empty(),"tài khoản vừa đăng nhập chỉ đọc được một lần")
	gate.trace().ensure_enter()
	gate.trace().ensure_enter()
	check(gate.log.lines==["enter_game"],"chặng vào game chỉ mở một lần")
	gate.perform("select",{"index":0})
	check(gate.pending_map()==35,"chọn nhân vật xong thì chờ infra đọc map")
	gate.finish_region(true)
	check(gate.phase()=="playing" and gate.pending_map()==0,"đọc map xong thì vào chơi")
	check(gate.speech().send("a",2,PackedByteArray([1])).is_empty(),"chưa mở thoại thì không gửi")
	gate.speech().open(true)
	check(gate.speech().receive("x").has("audio"),"mở thoại rồi thì nhận được tin")
	gate.abandon_region("hỏng")
	check(gate.phase()=="resource_error","ảnh nền hỏng thì dừng phiên")
	gate.free()
	return problems
