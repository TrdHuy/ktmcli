extends Node
# Bàn phím ảo che phần dưới màn hình. Khi ô đang gõ nằm trong phần bị che thì nâng cả giao diện lên, đóng bàn phím thì
# đưa về chỗ cũ. Áp dụng cho mọi ô nhập nằm trong `layers`.

# Khoảng hở dưới ô, tính theo chiều cao ô, đủ để thấy trọn nút đứng cùng hàng.
const ROOM := 0.75
# Chuyển từ ô này sang ô khác, bàn phím có thể báo đóng rồi mở lại ngay. Chờ một chút để giao diện không nháy.
const PATIENCE := 0.2

var layers:Control
var raised:Node                                             # lớp đang được nâng: layers, hoặc hộp thoại có CanvasLayer riêng
# Phần bị che giả để thử trên máy không có bàn phím ảo, theo đơn vị giao diện. Âm là hỏi hệ điều hành.
var pretend := -1.0
var lift := 0.0
var idle := 0.0

func _process(delta:float):
	var input := typing()
	var covered := covered_by_keyboard() if input else 0.0
	if covered>0:
		idle = 0
		var carrier:Node = input.get_canvas_layer_node()
		if not carrier:
			carrier = layers
		if carrier!=raised:
			move(0)
			raised = carrier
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
	if pretend>=0:
		return pretend
	# Trên web và máy tính, hỏi chiều cao chỉ nhận về một cảnh báo ở mỗi khung.
	if OS.has_feature("web") or not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	return to_view(DisplayServer.virtual_keyboard_get_height(),DisplayServer.window_get_size().y,get_viewport().get_visible_rect().size.y)

static func to_view(pixels:int,window:int,view:float) -> float:
	return pixels*view/window if window>0 else 0.0

func needed(input:Control,covered:float) -> float:
	var box := input.get_global_rect()
	# Vị trí khi chưa nâng. Tọa độ trong một CanvasLayer không tính phần dời của chính lớp đó.
	var top := box.position.y+(0.0 if raised is CanvasLayer else lift)
	var bottom := top+box.size.y*(1+ROOM)
	return clampf(bottom-(get_viewport().get_visible_rect().size.y-covered),0,maxf(0,top))

func move(value:float):
	if is_equal_approx(value,lift):
		return
	lift = value
	if not is_instance_valid(raised):
		return
	if raised is CanvasLayer:
		raised.offset.y = -lift
	else:
		raised.position.y = -lift
