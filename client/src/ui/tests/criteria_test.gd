extends RefCounted

# Tiêu chí xong của ui ở đợt 3, phần không cần gói nội dung.
const Ui = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func dialog(key:String,polite:=false,close:=false) -> Ui.Dialog:
	var result := Ui.Dialog.new()
	result.key = key
	result.content = key
	result.ok = {}
	result.polite = polite
	result.close = close
	return result

func at(ui:Ui.Ui,phase:String,change:=func(_frame): pass) -> void:
	var frame := Data.Frame.new()
	frame.update.phase = "ready"
	frame.phase = phase
	change.call(frame)
	ui.screen().update(0.016,frame)
	ui.screen().layout(Vector2(1280,720),0.0)

func run(root:Node):
	var ui:Ui.Ui = door.call("make")
	root.add_child(ui)
	var starting := Data.Frame.new()
	starting.update.phase = "checking"
	ui.screen().update(0.016,starting)
	ui.screen().layout(Vector2(1280,720),0.0)
	check(not ui.actions().screens().has("login") and not ui.actions().screens().has("map-loading"),"đang tải thì chưa hiện màn đăng nhập hay màn vào map")
	check(not ui.actions().surface().click_ready,"đang tải thì chưa chạm được vào cảnh")
	ui.screen().open(Data.Assets.new())
	at(ui,"guest")
	check(ui.actions().screens().has("login"),"tải xong thì hiện màn đăng nhập")
	check(ui.actions().drain().is_empty(),"chưa bấm gì thì không có thao tác")
	# Hộp thoại
	ui.panels().dialog(dialog("cho"))
	ui.panels().dialog(dialog("nhac",true))
	check(ui.actions().screens().has("dialog"),"hộp thoại hiện ngay")
	ui.panels().dialog(dialog("cho",false,true))
	at(ui,"guest")
	check(ui.actions().screens().has("dialog"),"hộp polite hiện khi hộp trước đóng")
	ui.panels().dialog(dialog("nhac",false,true))
	at(ui,"guest")
	check(not ui.actions().screens().has("dialog"),"close đóng đúng hộp theo key")
	# Vào game
	at(ui,"playing",func(frame): frame.link.role = 1; frame.link.name = "Thử")
	check(not ui.actions().screens().has("login"),"vào game thì đóng màn đăng nhập")
	check(ui.actions().surface().view==Vector2(1280,720),"Surface.view theo layout gần nhất")
	ui.feel(true,true)
	check(ui.actions().surface().calm,"chọn giảm chuyển động thì Surface báo cho game")
	ui.feel(true,false)
	check(not ui.actions().surface().calm,"bỏ chọn thì Surface thôi báo")
	var bag := Ui.PanelView.new()
	bag.panel = "bag"
	bag.data = {"cells":{"slots":{},"capacity":0,"used":0}}
	ui.panels().show(bag)
	check(ui.actions().surface().panels.has("bag"),"mở túi đồ")
	check(not ui.actions().surface().click_ready,"túi đồ đang mở thì chặn cảnh")
	at(ui,"disconnected")
	check(not ui.actions().surface().panels.has("bag"),"mất kết nối thì đóng bảng")
	ui.queue_free()
	return problems
