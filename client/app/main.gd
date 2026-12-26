extends Node

# Điểm vào của game: chỉ dựng client, mọi việc còn lại nằm trong src/. Tên node là tên màn mà trang web đọc.
func _ready():
	var client := preload("../src/module.gd").make()
	client.name = name
	add_child(client)
