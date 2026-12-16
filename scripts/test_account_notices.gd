extends SceneTree

const Access = preload("res://app/access.gd")
const Form = preload("res://ui/account/login/access.gd")
const Dialog = preload("res://ui/client_dialog.gd")

class Offline extends "res://infra/network/driver/session.gd":
	var down := false
	func configure() -> bool:
		return true
	func post(_path:String,_type:String,_body:PackedByteArray) -> Dictionary:
		sdk_unavailable = down
		return {}

func _initialize():
	verify.call_deferred()

func verify():
	var form := Form.new()
	var popup := Dialog.new()
	root.add_child(form)
	root.add_child(popup)
	form.show()
	form.open("register")
	form.confirm()
	var access := Access.new()
	var request:Dictionary = form.events.pop_front()
	var reply := access.step(request.action,request.fields)
	form.render(reply)
	popup.present(reply.dialog)
	assert(popup.current.title=="Lỗi đăng ký" and popup.current.content=="Email không hợp lệ!")
	assert(form.feedback.text.is_empty() and form.mode=="register")
	popup.frame.accept.pressed.emit()
	assert(not popup.visible and form.modal.visible)
	var offline := Offline.new()
	root.add_child(offline)
	for down in [true,false]:
		offline.down = down
		access.intent = "register"
		reply = access.complete(await offline.account_request("register",request.fields))
		assert(reply.dialog.title=="Lỗi đăng ký")
		assert(reply.dialog.content.contains("kiểm tra lại mạng")==down)
	offline.free()
	access.intent = "register"
	reply = access.complete({"code":0})
	form.render(reply)
	assert(form.mode=="register" and form.links.visible and reply.dialog.title=="Đăng ký")
	form.open("recover")
	form.events.clear()
	form.confirm()
	request = form.events.pop_front()
	assert(request.fields.size()==2 and not request.fields.has("password"))
	assert(access.step("recover",request.fields).dialog.content=="Tên đăng nhập không hợp lệ!")
	form.render({"page":"replace"})
	assert(form.entries.password.visible and not form.entries.email.visible)
	access.intent = "replace"
	reply = access.complete({"code":200})
	form.render(reply)
	assert(form.mode=="recover" and form.entries.email.visible and not form.entries.password.visible)
	assert(reply.dialog.content=="Cập nhật mật khẩu thành công!")
	access.intent = "email"
	reply = access.complete({})
	assert(reply.dialog.title=="Lỗi kết nối" and reply.page=="recover")
	form.free()
	popup.free()
	print("PASS account notices and return tabs")
	quit()
