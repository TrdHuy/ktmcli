extends RefCounted

# Tiêu chí xong của flow ở đợt 3.
const Flow = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
const Action = Flow.Verdict.Action
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func opened(changes:={}) -> Array:
	var flow:Flow.Flow = door.call("make")
	var setup := Flow.Setup.new()
	setup.origin = "http://127.0.0.1/"
	for key in changes:
		setup.set(key,changes[key])
	return [flow,flow.start(setup)]

func at(flow:Flow.Flow,phase:String,change:=func(_frame): pass) -> void:
	var frame := Data.Frame.new()
	frame.phase = phase
	frame.link.role = 1
	change.call(frame)
	flow.observe(frame,0)

func run(_root:Node):
	# Mở game: có mạng thì kiểm nội dung ngay; mất mạng hoặc mạng di động thì hỏi trước.
	var normal := opened()
	check(normal[1].update_now and normal[1].app_version==1 and normal[1].origin=="http://127.0.0.1/","cấu hình mở game")
	check(normal[0].take_dialogs().is_empty(),"có mạng thì không hỏi gì")
	for status in ["none","carrier"]:
		var opened_with := opened({"reachability":status})
		var asked:Array = opened_with[0].take_dialogs()
		check(not opened_with[1].update_now and asked.size()==1,"mạng %s: hỏi trước khi tải"%status)
		var answer:Flow.Verdict = opened_with[0].decide("answer_network",{"accepted":status=="carrier"})
		check(answer.action==(Action.START_UPDATE if status=="carrier" else Action.QUIT),"trả lời mạng %s"%status)
	# Thao tác theo phase.
	var flow:Flow.Flow = opened()[0]
	check(flow.decide("retry",{}).action==Action.START_UPDATE,"thử lại lúc tải nội dung")
	check(flow.decide("answer_update",{"accepted":true}).action==Action.ANSWER_UPDATE,"đồng ý tải tài nguyên")
	check(flow.decide("select",{"index":0}).action==Action.IGNORE,"chưa có danh sách thì không chọn được nhân vật")
	check(flow.decide("mount",{}).action==Action.IGNORE,"chưa vào game thì không cưỡi ngựa")
	check(flow.decide("save_feel",{}).action==Action.PASS,"rung và giảm chuyển động lưu được ở mọi phase")
	check(flow.decide("login",{"user":"a","password":"b"}).action==Action.PASS,"đăng nhập")
	at(flow,"roster")
	check(flow.decide("role_exit",{}).quit_after,"thoát ở màn chọn nhân vật: rời nhân vật rồi thoát")
	at(flow,"creation")
	flow.take_dialogs()
	check(flow.decide("create",{"nickname":"ab","sex":0,"village":1}).action==Action.IGNORE,"tên quá ngắn không gửi đi")
	check(flow.take_dialogs().size()==1,"tên quá ngắn thì báo lỗi")
	at(flow,"playing")
	flow.take_dialogs()
	for op in ["mount","open_bag","open_map","talk_npc","visit_stall","quick_item","auto_fight","aim","preview_pose","answer"]:
		check(flow.decide(op,{}).action==Action.PASS,"%s được phép khi đang chơi"%op)
	check(flow.decide("login",{}).action==Action.IGNORE,"đang chơi thì không đăng nhập")
	check(flow.decide("confirm_quit",{}).action==Action.IGNORE and flow.take_dialogs().size()==1,"thoát game phải hỏi lại")
	check(flow.decide("settings_quit",{}).action==Action.QUIT,"đồng ý thoát")
	# Nhắc bản cũ: Unity bấm OK là thoát game, cả ở màn chọn nhân vật lẫn khi đang chơi.
	for phase in ["roster","playing"]:
		var old:Flow.Flow = opened()[0]
		at(old,phase)
		old.take_dialogs()
		check(old.decide("exit_game",{}).action==Action.IGNORE,"%s: không có lời nhắc thì không thoát"%phase)
		old.warn_version("Phiên bản đã cũ")
		var notes := old.take_dialogs()
		check(notes.size()==1 and notes[0].ok.get("op")=="exit_game","%s: nhắc bản cũ một lần"%phase)
		check(old.decide("exit_game",{}).action==Action.QUIT,"%s: đồng ý lời nhắc bản cũ thì thoát game"%phase)
	at(flow,"disconnected")
	check(flow.decide("reconnect",{}).action==Action.PASS,"mất kết nối thì vào lại được")
	# Tài khoản nhanh (KiemTheMobile#433): vòng chờ nằm ở thẻ nên không có hộp chờ, lỗi thì vẫn báo; xóa chỉ ở màn đăng nhập.
	check(flow.decide("login_saved",{"user":"a"}).action==Action.IGNORE and flow.decide("forget_account",{"user":"a"}).action==Action.IGNORE,"ngoài màn đăng nhập thì không dùng tài khoản đã nhớ")
	# Lệnh đóng hộp có nội dung rỗng, không tính.
	var said := func(from): return from.take_dialogs().filter(func(d): return d.content!="").size()
	var fast:Flow.Flow = opened()[0]
	at(fast,"guest")
	fast.take_dialogs()
	check(fast.decide("forget_account",{"user":"a"}).action==Action.PASS,"xóa tài khoản đã nhớ")
	check(fast.decide("login_saved",{"user":"a"}).op=="login_saved","đăng nhập bằng tài khoản đã nhớ")
	at(fast,"guest",func(frame): frame.link.failure = "Không mở được")
	check(said.call(fast)==1,"không mở được mật khẩu thì báo dù phase không đổi")
	check(fast.decide("login_saved",{"user":"a"}).op=="login_saved","lỗi xong thì bấm lại được")
	at(fast,"authenticating")
	at(fast,"authenticating",func(frame): frame.link.login_wait = "directory")
	check(said.call(fast)==0,"đăng nhập nhanh thì không che màn bằng hộp chờ")
	at(fast,"guest",func(frame): frame.link.failure = "Quá giờ")
	check(said.call(fast)==1,"đăng nhập nhanh lỗi thì báo lý do")
	fast.decide("login",{"user":"a","password":"b"})
	at(fast,"authenticating")
	check(said.call(fast)==1,"đăng nhập bằng tay vẫn có hộp chờ")
	# Hộp thoại theo phase, mỗi lần đổi báo một lần.
	flow = opened()[0]
	var refuse := func(frame): frame.link.failure = "Sai mật khẩu"
	at(flow,"authenticating")
	flow.take_dialogs()
	at(flow,"guest",refuse)
	var shown := flow.take_dialogs()
	check(shown.any(func(dialog): return dialog.content=="Sai mật khẩu"),"lỗi đăng nhập hiện thành hộp thoại")
	at(flow,"guest",refuse)
	check(flow.take_dialogs().is_empty(),"lỗi cũ không hiện lại")
	# Khán giả (#237).
	var viewer := opened({"watch_route":"/bot","watch_ticket":"ve"})
	check(viewer[1].spectate and viewer[1].watch_route=="/bot","trang web đặt route thì vào chế độ khán giả")
	at(viewer[0],"playing",func(frame): frame.watch.active = true)
	for op in ["open_bag","profile","tree","inspect_item","book","settings","preview_pose","save_feel"]:
		check(viewer[0].decide(op,{}).action==Action.PASS,"khán giả được mở %s"%op)
	for op in ["login","mount","use_items","chat","shop","talk_npc","revive","auto_fight","aim"]:
		check(viewer[0].decide(op,{}).action==Action.IGNORE,"khán giả không được %s"%op)
	viewer[0].take_dialogs()
	at(viewer[0],"playing",func(frame): frame.watch.active = true; frame.watch.ended = "bot dừng")
	check(viewer[0].take_dialogs().size()==1,"kết thúc xem thì báo lý do")
	# Tài khoản.
	var page := flow.accounts().step("register",{"user":"a","password":"b","repeat_password":"c","email":"","phone":""})
	check(page.submit.is_empty() and not page.error.is_empty(),"form sai thì báo lỗi, không gửi SDK")
	return problems
