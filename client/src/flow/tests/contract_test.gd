extends RefCounted

const Flow = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeAccounts extends Flow.Accounts:
	func step(action: String, _fields: Dictionary) -> Flow.AccountPage:
		var page := Flow.AccountPage.new()
		page.submit = action
		return page
	func complete(_reply: Dictionary) -> Flow.AccountPage:
		return Flow.AccountPage.new()
	func clear() -> void: pass

# Luật nhỏ nhất: hỏi mạng, chỉ cho đăng nhập ở guest, báo khi mất kết nối, khán giả chỉ được xem.
class FakeFlow extends Flow.Flow:
	var book := FakeAccounts.new()
	var phase := "guest"
	var watching := false
	var queue:Array[Flow.Dialog] = []
	func ask(text:String,ok) -> void:
		var dialog := Flow.Dialog.new()
		dialog.content = text
		dialog.ok = ok
		queue.append(dialog)
	func start(setup: Flow.Setup) -> Flow.Plan:
		var plan := Flow.Plan.new()
		plan.origin = setup.origin
		watching = not setup.watch_route.is_empty()
		plan.spectate = watching
		plan.update_now = setup.reachability!="none"
		if not plan.update_now:
			ask("Cần có mạng.",{"op":"answer_network","accepted":false})
		return plan
	func decide(op: String, data: Dictionary) -> Flow.Verdict:
		var verdict := Flow.Verdict.new()
		verdict.op = op
		if op=="answer_network":
			verdict.action = Flow.Verdict.Action.START_UPDATE if data.accepted else Flow.Verdict.Action.QUIT
		elif watching:
			verdict.action = Flow.Verdict.Action.PASS if op=="open_bag" else Flow.Verdict.Action.IGNORE
		elif (op=="login")==(phase=="guest"):
			verdict.action = Flow.Verdict.Action.PASS
		return verdict
	func observe(frame: Data.Frame, _failed_pack: int) -> void:
		if frame.phase!=phase and frame.phase=="lost":
			ask(frame.link.failure,{})
		phase = frame.phase
	func warn_version(text: String) -> void: ask(text,{"op":"exit_game"})
	func take_dialogs() -> Array[Flow.Dialog]:
		var out := queue
		queue = []
		return out
	func accounts() -> Flow.Accounts: return book

func run():
	var flow:Flow.Flow = FakeFlow.new()
	var setup := Flow.Setup.new()
	setup.reachability = "none"
	check(not flow.start(setup).update_now,"không có mạng thì chưa kiểm nội dung")
	var dialogs := flow.take_dialogs()
	check(dialogs.size()==1 and dialogs[0].cancel==null,"hỏi về mạng bằng đúng một hộp thoại")
	check(flow.take_dialogs().is_empty(),"hộp thoại chỉ lấy được một lần")
	check(flow.decide("answer_network",{"accepted":false}).action==Flow.Verdict.Action.QUIT,"từ chối thì thoát")
	check(flow.decide("login",{}).action==Flow.Verdict.Action.PASS,"đăng nhập được ở guest")
	check(flow.decide("mount",{}).action==Flow.Verdict.Action.IGNORE,"chưa vào game thì không cưỡi ngựa")
	var frame := Data.Frame.new()
	frame.phase = "lost"
	frame.link.failure = "Mất kết nối"
	flow.observe(frame,0)
	flow.observe(frame,0)
	check(flow.take_dialogs().size()==1,"đổi phase chỉ báo một lần")
	check(flow.accounts().step("register",{}).submit=="register","AccountPage.submit cho biết việc cần gửi")
	var viewer:Flow.Flow = FakeFlow.new()
	setup.watch_route = "/bot"
	check(viewer.start(setup).spectate,"có route thì vào chế độ khán giả")
	check(viewer.decide("open_bag",{}).action==Flow.Verdict.Action.PASS,"khán giả mở được túi đồ")
	check(viewer.decide("use_items",{}).action==Flow.Verdict.Action.IGNORE,"khán giả không dùng đồ")
	return problems
