extends RefCounted

# Tiêu chí xong của gốc ở đợt 3: cửa dựng được cả bốn module. Không add_child, nên không tải gì.
const Root = preload("../module.gd")
var door:Script = preload("../module.gd")

func run(_root:Node):
	var client:Root.Client = door.call("make")
	var snapshot := client.snapshot()
	client.free()
	return [] if snapshot.phase=="guest" and not snapshot.online and snapshot.panels.is_empty() else ["mới tạo: guest, chưa vào game, chưa mở bảng"]
