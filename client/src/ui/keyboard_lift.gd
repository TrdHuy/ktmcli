extends Node
# Bàn phím ảo che phần dưới màn hình. Khi ô đang gõ nằm trong phần bị che thì nâng cả giao diện lên, đóng bàn phím thì
# đưa về chỗ cũ. Áp dụng cho mọi ô nhập nằm trong `layers`.

# Khoảng hở dưới ô, tính theo chiều cao ô, đủ để thấy trọn nút đứng cùng hàng.
const ROOM := 0.75
# Chuyển từ ô này sang ô khác, bàn phím có thể báo đóng rồi mở lại ngay. Chờ một chút để giao diện không nháy.
const PATIENCE := 0.2

var layers:Control
# Chiều cao bàn phím và cửa sổ theo điểm ảnh thật. Bài test thay bằng số giả.
var keyboard := func() -> int: return DisplayServer.virtual_keyboard_get_height()
var screen := func() -> int: return DisplayServer.window_get_size().y
var lift := 0.0
var idle := 0.0

func _init(target:Control):
	layers = target

func _process(delta:float):
	var input := typing()
	var covered := covered_by_keyboard() if input else 0.0
	if covered>0:
		idle = 0
		move(needed(input,covered))
	elif lift>0:
		idle += delta
		if idle>=PATIENCE:
			move(0)

func typing() -> Control:
	var owner_now := get_viewport().gui_get_focus_owner()
	if (owner_now is LineEdit or owner_now is TextEdit) and layers.is_ancestor_of(owner_now) and owner_now.is_visible_in_tree():
		return owner_now
	return null

# Phần bị che, đổi từ điểm ảnh thật sang đơn vị của giao diện.
func covered_by_keyboard() -> float:
	var height:int = screen.call()
	return keyboard.call()*get_viewport().get_visible_rect().size.y/height if height>0 else 0.0

func needed(input:Control,covered:float) -> float:
	var box := input.get_global_rect()
	var top := box.position.y+lift                          # vị trí khi chưa nâng
	var bottom := top+box.size.y*(1+ROOM)
	return clampf(bottom-(get_viewport().get_visible_rect().size.y-covered),0,maxf(0,top))

func move(value:float):
	if is_equal_approx(value,lift):
		return
	lift = value
	layers.position.y = -lift
