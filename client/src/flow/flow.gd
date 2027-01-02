# Cửa của flow: xét thao tác theo session_rules.gd, và đổi phase, lỗi, tiến độ thành hộp thoại.
extends "contract/flow.gd"

const Rules = preload("session_rules.gd")
const Words = preload("client_dialog.gd")
const Outbox = preload("outbox.gd")
const MAP_RETRY := "map_retry"
const PACK_RETRY := "pack_retry"
# ktmcore chưa biết các thao tác này: màn hình của game phát ra, chỉ dùng khi đang chơi.
const PLAY_OPS := ["open_map","talk_npc","visit_stall","quick_item","auto_fight","aim","guide_next","guide_skip","guide_restart","guide_start","dojo"]
# Dùng được ở mọi phase, không gửi gì lên server.
const LOCAL_OPS := ["preview_pose","toggle_trial"]
# Lỗi tải mà thử lại trong cùng lần chạy không cứu được: nút trên màn hình là nút thoát.
const FATAL := ["loading_image","missing_pack","pack_exhausted"]

var quick := false                                        # đang đăng nhập bằng tài khoản đã nhớ
var rules := Rules.new()
var outbox := Outbox.new()
var book := preload("accounts.gd").new(outbox)
var settings := {}
var platform := ""
# Đang chờ trả lời câu hỏi về mạng.
var network_pending := false
# Đang nhắc bản cũ. Người chơi đồng ý thì thoát game, ở mọi phase.
var outdated := false
# Bước và lý do lỗi của lần kiểm nội dung, chép lại vì Frame chỉ có giá trị trong khung của nó.
var update_phase := ""
var update_reason := ""
var update_asked := false
var previous := "guest"
# Lỗi đã báo ở màn chọn server.
var server_failure := ""
var map_retry := {}
var pack_serial := 0
var watch_progress := ""
var watch_ended := ""

func start(setup:Setup) -> Plan:
	platform = setup.platform
	settings = rules.config(setup.origin)
	rules.watch({"route":setup.watch_route,"ticket":setup.watch_ticket})
	var plan := Plan.new()
	plan.origin = settings.origin
	plan.app_version = settings.app_version
	plan.spectate = rules.spectating
	plan.watch_route = setup.watch_route
	plan.watch_ticket = setup.watch_ticket
	var question:Dictionary = preload("network_gate.gd").dialog(setup.reachability)
	network_pending = not question.is_empty()
	plan.update_now = not network_pending
	if network_pending:
		outbox.present(question)
	return plan

func decide(op:String,data:Dictionary) -> Verdict:
	var verdict := Verdict.new()
	var intent := data.duplicate()
	intent.op = op
	verdict.op = judge(op,intent)
	match verdict.op:
		"":
			pass
		"invalid":
			outbox.present(Words.message(rules.issue,rules.issue_title,{}))
		"confirm_quit":
			outbox.present(Words.message("Xác nhận thoát khỏi Game?","Thoát Game",{"op":"settings_quit"},{}))
		"exit_game","settings_quit":
			verdict.action = Verdict.Action.QUIT
		"answer_network":
			if network_pending:
				network_pending = false
				verdict.action = Verdict.Action.START_UPDATE if data.accepted else Verdict.Action.QUIT
		"answer_update":
			verdict.action = Verdict.Action.ANSWER_UPDATE
			verdict.accepted = data.accepted
		"answer_app_update":
			var answer:Dictionary = preload("store_update.gd").answer(settings,platform,
				{"phase":update_phase,"reason":update_reason},intent)
			if answer.get("quit",false):
				verdict.action = Verdict.Action.QUIT
				verdict.url = answer.store
		"retry":
			verdict.action = Verdict.Action.QUIT if update_reason in FATAL else Verdict.Action.START_UPDATE
		_:
			verdict.action = Verdict.Action.PASS
			verdict.quit_after = verdict.op=="role_exit"
			if verdict.op=="server":
				server_failure = ""
	return verdict

# Tên thao tác được phép, rỗng khi không, "invalid" khi người chơi nhập sai.
func judge(op:String,intent:Dictionary) -> String:
	if outdated and op=="exit_game" or op=="save_feel":
		return op
	if rules.spectating and rules.grip!=Rules.Grip.MINE:
		return rules.decide(intent)
	if op in LOCAL_OPS or op in PLAY_OPS and rules.phase=="playing":
		return op
	if op=="forget_account":
		return op if rules.phase in ["guest","lost"] and not rules.spectating else ""
	if op=="login_saved":
		# Cùng điều kiện với đăng nhập bằng tay. Mật khẩu ở kho khóa, đây chỉ cần có chữ.
		quick = not rules.spectating and rules.decide({"op":"login","user":intent.user,"password":"*","remember":true})=="login"
		return op if quick else ""
	return "" if op in PLAY_OPS else rules.decide(intent)

func observe(frame:Data.Frame,failed_pack:int) -> void:
	update_phase = frame.update.phase
	update_reason = frame.update.reason
	rules.grip = frame.watch.grip
	ask_update()
	var link := frame.link
	if previous==frame.phase:
		if frame.phase=="servers" and link.servers and link.failure and link.failure!=server_failure:
			server_failure = link.failure
			outbox.present(Words.message(link.failure,link.failure_title if link.failure_title else "Lỗi",{}))
		elif quick and frame.phase in ["guest","lost"] and link.failure:
			quick = false
			rules.observe({"phase":frame.phase,"role":link.role})     # chưa rời màn đăng nhập: cho bấm lại
			outbox.present(Words.message(link.failure,"Lỗi đăng nhập",{}))
	else:
		change(frame)
	if frame.phase=="authenticating":
		wait(link.login_wait if link.login_wait else "login")
	retry_map(frame)
	retry_pack(failed_pack)
	if rules.spectating:
		report_watch(frame)

# Câu hỏi "có tài nguyên cần tải", một lần cho mỗi lần kiểm.
func ask_update():
	var asking := update_phase=="confirm"
	if asking and not update_asked:
		outbox.present(Words.update_resources())
	update_asked = asking

func change(frame:Data.Frame):
	var link := frame.link
	previous = frame.phase
	rules.observe({"phase":frame.phase,"role":link.role})
	if frame.phase=="servers":
		server_failure = link.failure
	if frame.phase=="authenticating":
		return
	quick = false
	outbox.close(Outbox.VERSION)
	outdated = false
	if frame.phase=="role_error":
		outbox.present(Words.message(link.role_error,link.role_title,{"op":"role_back"}))
	else:
		outbox.present(Words.session(frame.phase,link.failure,link.failure_title))

func wait(stage:String):
	if stage==rules.login_wait:
		return
	rules.login_wait = stage
	outbox.close(Outbox.VERSION)
	# Bấm tài khoản nhanh thì vòng chờ nằm ngay ở thẻ đó (KiemTheMobile#433).
	if not (quick and stage in ["login","directory"]):
		outbox.present(Words.waiting(stage))

# Map tải lỗi và đang tự thử lại: báo cho tới khi tải tiếp được.
func retry_map(frame:Data.Frame):
	var loading := frame.link.loading
	var warning := {}
	if frame.phase=="loading_region" and loading.has("retry_title"):
		warning = Words.message(loading.message,loading.retry_title)
	if warning==map_retry:
		return
	map_retry = warning
	outbox.present(warning,MAP_RETRY,true)

# Gói hình tải lỗi lúc đang chơi. Bấm OK là thử lại đúng gói đó.
func retry_pack(serial:int):
	if serial==pack_serial:
		return
	pack_serial = serial
	outbox.present(pack_warning(),PACK_RETRY,true)

func pack_warning() -> Dictionary:
	return {} if not pack_serial else Words.message("Không thể tải gói tài nguyên. Ấn OK để thử lại.","Không thể tải tài nguyên",
		{"op":"retry_scene_pack","serial":pack_serial})

# Ảnh chụp của bot được nạp trước khi dựng cảnh, có thể mất vài giây.
func report_watch(frame:Data.Frame):
	var watch := frame.watch
	if frame.phase=="entering" and watch.loading and watch.ended.is_empty():
		var text:String = preload("spectator_progress.gd").text(watch.loading)
		if text!=watch_progress:
			watch_progress = text
			outbox.present(Words.message(text))
	if watch.ended and watch.ended!=watch_ended:
		watch_ended = watch.ended
		outbox.present(Words.message(watch.ended+("\n\n"+watch.detail if watch.detail else ""),"Kết thúc xem",{}))
		# Hộp vừa hiện thay mọi hộp đang mở; câu hỏi thử lại chưa trả lời thì đợi tới lượt.
		if map_retry:
			outbox.present(map_retry,MAP_RETRY,true)
		if pack_serial:
			outbox.present(pack_warning(),PACK_RETRY,true)

func warn_version(text:String) -> void:
	outdated = true
	outbox.present(Words.message(text,"Thông báo",{"op":"exit_game"}),Outbox.VERSION,true)

func take_dialogs() -> Array[Dialog]:
	return outbox.take()

func accounts() -> Accounts:
	return book
