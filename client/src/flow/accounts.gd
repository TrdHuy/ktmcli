# Các bước tài khoản: access.gd xét từng bước, file này đổi kết quả thành AccountPage và hộp thoại đi kèm.
extends "contract/accounts.gd"

const Words = preload("client_dialog.gd")

var access := preload("access.gd").new()
var outbox

func _init(shared):
	outbox = shared

func step(action:String,fields:Dictionary) -> AccountPage:
	var result:Dictionary = access.step(action,fields)
	if result.has("submit"):
		outbox.present(Words.waiting(result.submit))
	return page(result)

func complete(reply:Dictionary) -> AccountPage:
	outbox.close()
	return page(access.complete(reply))

func clear():
	access.clear()

func page(result:Dictionary) -> AccountPage:
	if result.has("dialog"):
		outbox.present(result.dialog)
	var next := AccountPage.new()
	for key in result:
		if key!="dialog":
			next.set(key,result[key])
	return next
