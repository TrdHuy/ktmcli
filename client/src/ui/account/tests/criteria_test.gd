extends RefCounted

# Tiêu chí xong của account, không cần ảnh. Hình từng màn do scripts/test_ui_module.gd so.
const Account = preload("../module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func run(root:Node):
	var view := Vector2(1280,720)
	var entry:Account.Entry = door.call("make")
	root.add_child(entry)
	entry.layout(view)
	entry.show_phase("guest",[],[])
	check(entry.screen()==Account.Entry.Screen.LOGIN,"phase guest thì hiện ô đăng nhập")
	entry.offer_remember(false)
	entry.prefill("nguoi","mat khau")
	entry.hide_login()
	check(entry.screen()==Account.Entry.Screen.NONE,"đang nối tới server thì cất ô đăng nhập")
	entry.show_phase("guest",[],[])
	check(not entry.show_waiting_roster({}),"thiếu ảnh thì không mở khung sớm")
	check(not entry.has_error() and entry.take_error().is_empty() and entry.drain().is_empty(),"chưa bấm thì không có gì để lấy")
	entry.show_phase("playing",[],[])
	check(entry.screen()==Account.Entry.Screen.NONE,"đang chơi thì không còn màn tài khoản")
	entry.queue_free()

	var servers:Account.Servers = door.call("make_servers")
	root.add_child(servers)
	servers.layout(view)
	servers.open({"servers":[],"recent":-1})
	check(servers.drain().is_empty(),"mở màn máy chủ không tự chọn")
	servers.queue_free()

	var access:Account.Access = door.call("make_access")
	root.add_child(access)
	access.layout(view)
	access.render({"error":"Sai mã"})
	check(not access.covering(),"chỉ có câu lỗi thì không mở bảng")
	access.set_busy(true)
	access.set_busy(false)
	check(access.drain().is_empty(),"khóa rồi mở nút không sinh thao tác")
	access.queue_free()
	return problems
