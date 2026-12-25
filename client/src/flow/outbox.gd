# Hộp thoại đang chờ gốc lấy. Mọi hộp của phiên dùng chung một key nên hộp sau thay hộp trước, như app/main.gd cũ.
extends RefCounted

const Dialog = preload("contract/dialog.gd")
const SESSION := "session"
const VERSION := "version"

var queue:Array[Dialog] = []

# Bảng rỗng nghĩa là đóng hộp đang mở.
func present(data:Dictionary,key:=SESSION,polite:=false):
	if data.is_empty():
		close(key)
		return
	var next := Dialog.new()
	next.key = key
	next.polite = polite
	next.title = data.title
	next.content = data.content
	next.ok = data.ok
	next.cancel = data.cancel
	queue.append(next)

func close(key:=SESSION):
	var next := Dialog.new()
	next.key = key
	next.close = true
	queue.append(next)

func take() -> Array[Dialog]:
	var result := queue
	queue = []
	return result
