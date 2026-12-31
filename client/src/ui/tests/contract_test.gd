extends RefCounted

const Ui = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeScreen extends Ui.Screen:
	var phase := ""
	var opened := false
	var drawn := 0
	func update(_delta: float, frame: Data.Frame) -> void: phase = frame.phase
	func holding() -> bool: return false
	func open(_assets: Data.Assets) -> void: opened = true
	func decorate(_kind: Ui.Screen.Art, _art: Dictionary) -> void: pass
	func layout(_view: Vector2, _margin: float) -> void: pass
	func draw(_scene: Ui.Scene) -> void: drawn += 1

class FakePanels extends Ui.Panels:
	var open := {}
	var dialogs := {}
	func show(view: Ui.PanelView) -> void:
		if view.panel=="close":
			open.erase(view.data.panel)
		else:
			open[view.panel] = true
	func notice(_text: String) -> void: pass
	func dialog(dialog: Ui.Dialog) -> void:
		if dialog.close:
			dialogs.erase(dialog.key)
		elif not dialog.polite or dialogs.is_empty():
			dialogs[dialog.key] = dialog
	func account(_page: Ui.AccountPage) -> void: pass
	func prefill(_user: String, _password: String, _available: bool) -> void: pass
	var can_send := false
	func recording(clip: Dictionary) -> void: can_send = clip.ready

class FakeActions extends Ui.Actions:
	var panels:FakePanels
	var queue:Array[Ui.Intent] = []
	func press(op:String,data:={}) -> void:
		var intent := Ui.Intent.new()
		intent.op = op
		intent.data = data
		queue.append(intent)
	func drain() -> Array[Ui.Intent]:
		var out := queue
		queue = []
		return out
	var sounds := PackedStringArray()
	var buzz := 0
	func take_sounds() -> PackedStringArray:
		var out := sounds
		sounds = PackedStringArray()
		return out
	var vibration := true
	var calm := false
	func take_vibration() -> int:
		var out := buzz if vibration else 0
		buzz = 0
		return out
	func hit(point: Vector2) -> Ui.Hit:
		var result := Ui.Hit.new()
		if point.x>1000:
			result.where = Ui.Hit.Where.SKILL
			result.slot = 2
		return result
	func surface() -> Ui.Surface:
		var result := Ui.Surface.new()
		result.panels = panels.open
		result.click_ready = panels.open.is_empty()
		result.label_heights = {7:96.0}
		return result
	func screens() -> Array: return []
	func watch_report() -> Dictionary: return {}

class FakeUi extends Ui.Ui:
	var view := FakeScreen.new()
	var windows := FakePanels.new()
	var hands := FakeActions.new()
	func _init():
		hands.panels = windows
	func screen() -> Ui.Screen: return view
	func panels() -> Ui.Panels: return windows
	func actions() -> Ui.Actions: return hands
	func read_only() -> void: pass
	func feel(vibration: bool, calm: bool) -> void:
		hands.vibration = vibration
		hands.calm = calm
	func trace_panels() -> void: pass

func panel(name:String,data:Dictionary) -> Ui.PanelView:
	var view := Ui.PanelView.new()
	view.panel = name
	view.data = data
	return view

func run():
	var ui := FakeUi.new()
	ui.hands.press("open_bag")
	var intents := ui.actions().drain()
	check(intents.size()==1 and Ui.Intent.OPS.has(intents[0].op),"thao tác có tên trong Intent.OPS")
	check(ui.actions().drain().is_empty(),"thao tác chỉ lấy được một lần")
	check(ui.actions().surface().click_ready,"không có bảng nào thì chạm được vào cảnh")
	check(Ui.Surface.new().label_heights.is_empty() and ui.actions().surface().label_heights=={7:96.0},"Surface báo chiều cao nhãn theo id, chưa có nhãn thì rỗng")
	ui.panels().show(panel("bag",{"cells":{}}))
	check(ui.actions().surface().panels.has("bag") and not ui.actions().surface().click_ready,"bảng mở thì chặn cảnh")
	ui.panels().show(panel("close",{"panel":"bag"}))
	check(ui.actions().surface().click_ready,"đóng bảng thì chạm được vào cảnh")
	var hit := ui.actions().hit(Vector2(1200,600))
	check(hit.where==Ui.Hit.Where.SKILL and hit.slot==2,"điểm chạm cho biết ô kỹ năng")
	var dialog := Ui.Dialog.new()
	dialog.key = "cho"
	ui.panels().dialog(dialog)
	var polite := Ui.Dialog.new()
	polite.key = "nhac"
	polite.polite = true
	ui.panels().dialog(polite)
	check(ui.windows.dialogs.keys()==["cho"],"hộp polite chờ hộp đang mở")
	ui.panels().recording({"ready":true})
	check(ui.windows.can_send,"ghi được thì gửi được")
	ui.panels().recording({"ready":false})
	check(not ui.windows.can_send,"không ghi được thì không gửi được")
	ui.hands.sounds = ["jade_click","silk_whoosh"]
	ui.hands.buzz = 12
	var sounds := ui.actions().take_sounds()
	check(sounds==PackedStringArray(["jade_click","silk_whoosh"]) and Array(sounds).all(func(sound): return sound in Ui.Actions.SOUNDS),
		"âm báo theo thứ tự, tên có trong SOUNDS")
	check(ui.actions().take_sounds().is_empty(),"mỗi âm chỉ lấy được một lần")
	check(ui.actions().take_vibration()==12 and ui.actions().take_vibration()==0,"nhịp rung chỉ lấy được một lần")
	ui.feel(false,true)
	ui.hands.buzz = 12
	check(ui.actions().take_vibration()==0 and ui.hands.calm,"tắt rung thì không báo rung")
	check(Ui.Intent.OPS.save_settings==["values"] and Ui.Intent.OPS.save_feel==["vibration","calm"],"rung và giảm chuyển động đi riêng, không chung với thiết lập gửi server")
	for name in Ui.PanelView.PANELS:
		check(Ui.PanelView.PANELS[name] is Array,"bảng %s phải ghi khóa"%name)
	ui.free()
	return problems
