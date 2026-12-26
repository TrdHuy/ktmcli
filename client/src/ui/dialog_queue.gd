# Hộp thoại hệ thống: một hộp mỗi lúc. Hộp lịch sự (polite) đợi tới lượt.
extends RefCounted

const Dialog = preload("contract/dialog.gd")
# Hộp có key này vẽ bằng khung chào mừng, khi ảnh của nó đã có.
const WELCOME := "welcome"

var state
var waiting := []
var welcome_art := {}

func _init(shared):
	state = shared

func receive(dialog:Dialog):
	var box = state.view.client_dialog
	var shown:bool = box.visible and box.current.get("key","")==dialog.key
	waiting = waiting.filter(func(row): return row.key!=dialog.key)
	if dialog.close:
		if shown:
			box.dismiss()
		return
	var row := {"key":dialog.key,"title":dialog.title,"content":dialog.content,"ok":dialog.ok,"cancel":dialog.cancel,
		"welcome":dialog.key==WELCOME}
	if dialog.polite and box.visible and not shown:
		waiting.append(row)
	else:
		present(row)

func present(row:Dictionary):
	state.view.client_dialog.present(row,welcome_art if row.welcome else {})

func advance():
	if waiting and not state.view.client_dialog.visible:
		present(waiting.pop_front())
