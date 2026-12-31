extends RefCounted

# Bản giả: đăng nhập, chọn máy chủ, chọn nhân vật.
const Account = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeEntry extends Account.Entry:
	var now := Screen.NONE
	var user := ""
	var events := []
	var issue := {}
	var picture:Texture2D
	func decorate(_sheet: Texture2D) -> void: pass
	func set_logo(texture: Texture2D) -> void: picture = texture
	func logo() -> Texture2D: return picture
	func set_roster_art(_art: Dictionary) -> void: pass
	func set_factions(_factions: Dictionary) -> void: pass
	func layout(_view: Vector2) -> void: pass
	func show_phase(phase: String, choices: Array, _villages: Array) -> void:
		now = {"guest":Screen.LOGIN,"roster":Screen.SELECT,"creation":Screen.CREATE}.get(phase,Screen.NONE)
		if now==Screen.SELECT and choices.is_empty():
			issue = {"title":"Lỗi","content":"Xin hãy chọn một nhân vật."}
	func show_waiting_roster(skins: Dictionary) -> bool:
		if skins.is_empty() or now==Screen.SELECT:
			return false
		now = Screen.SELECT
		return true
	func hide_login() -> void: now = Screen.NONE
	func screen() -> Screen: return now
	func offer_remember(_available: bool) -> void: pass
	func prefill(name_: String, _password: String) -> void: user = name_
	func clear_credentials() -> void: user = ""
	func forget(name_: String) -> void:
		if user==name_:
			clear_credentials()
	func has_error() -> bool: return not issue.is_empty()
	func take_error() -> Dictionary:
		var result := issue
		issue = {}
		return result
	func drain() -> Array:
		var result := events
		events = []
		return result
	func submit():
		events.append({"op":"login","user":user,"password":"","remember":false})

class FakeServers extends Account.Servers:
	var events := []
	func decorate(_sheet: Texture2D) -> void: pass
	func layout(_view: Vector2) -> void: pass
	func open(data: Dictionary) -> void: events = [{"op":"server","id":data.recent}]
	func drain() -> Array:
		var result := events
		events = []
		return result

class FakeAccess extends Account.Access:
	var page := ""
	var busy := false
	func decorate(_sheet: Texture2D, _glyphs: Texture2D) -> void: pass
	func layout(_view: Vector2) -> void: pass
	func covering() -> bool: return page!=""
	func set_busy(value: bool) -> void: busy = value
	func render(result: Dictionary) -> void: page = result.get("page",page)
	func drain() -> Array: return []

class FakeQuick extends Account.Quick:
	var rows := []
	var waiting := ""
	var events := []
	func layout(_view: Vector2) -> void: pass
	func show_accounts(list: Array, _factions: Dictionary) -> void: rows = list
	func set_waiting(user: String) -> void: waiting = user
	func drain() -> Array:
		var result := events
		events = []
		return result
	func press(index: int) -> void:
		if not waiting:
			var row:Dictionary = rows[index]
			events.append({"op":"login_saved" if row.ready else "type_password","user":row.user})

func run():
	var entry := FakeEntry.new()
	entry.show_phase("guest",[],[])
	check(entry.screen()==Account.Entry.Screen.LOGIN,"phase guest thì hiện ô đăng nhập")
	entry.prefill("a","b")
	entry.submit()
	var rows := entry.drain()
	check(rows.size()==1 and rows[0].op=="login" and rows[0].user=="a" and entry.drain().is_empty(),"thao tác chỉ lấy được một lần")
	entry.forget("khác")
	check(entry.user=="a","xóa tài khoản khác thì ô đăng nhập giữ nguyên")
	entry.forget("a")
	check(entry.user=="","xóa đúng tài khoản trong ô thì ô trống")
	entry.hide_login()
	check(entry.show_waiting_roster({"scene":true}) and not entry.show_waiting_roster({"scene":true}),"khung chọn nhân vật chỉ mở sớm một lần")
	entry.show_phase("roster",[],[])
	check(entry.has_error() and entry.take_error().has("content") and not entry.has_error(),"câu báo lỗi chỉ lấy được một lần")
	entry.free()
	var servers := FakeServers.new()
	servers.open({"servers":[],"recent":3})
	check(servers.drain()[0].id==3,"chọn máy chủ thì có mã")
	servers.free()
	var access := FakeAccess.new()
	access.render({"error":"Sai mã"})
	check(not access.covering(),"chỉ có câu lỗi thì không mở bảng")
	access.render({"page":"register"})
	check(access.covering(),"có page thì mở bảng")
	access.free()
	var quick := FakeQuick.new()
	quick.show_accounts([{"user":"a","ready":true},{"user":"b","ready":false}],{})
	quick.press(0)
	check(quick.drain()==[{"op":"login_saved","user":"a"}] and quick.drain().is_empty(),"máy giữ mật khẩu thì bấm là đăng nhập")
	quick.press(1)
	check(quick.drain()==[{"op":"type_password","user":"b"}],"máy không giữ mật khẩu thì phải gõ")
	quick.set_waiting("a")
	quick.press(1)
	check(quick.drain().is_empty(),"đang chờ thì không bấm được dòng nào")
	quick.set_waiting("")
	quick.press(0)
	check(quick.drain().size()==1,"hết chờ hoặc lỗi thì bấm lại được")
	quick.free()
	return problems
