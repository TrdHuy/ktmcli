extends Node
# Một chỗ nghe tín hiệu của mọi nút: đếm tiếng bấm, và co, sáng nút khi chạm rồi nảy nhẹ khi nhả (KiemTheMobile#300).
# Godot tự lo phần chạm: ngón thứ hai, kéo ra ngoài, nút mờ, nút bị ẩn hay cú chạm bị hủy đều kết thúc bằng `button_up`.
const SHRINK := 12.0    # nút co chừng này điểm ở cạnh dài, tối đa 14%, để nút dài không xô mạnh
const LIGHT := Color(1.45,1.4,1.25)

var pending := 0
var held := []

func _ready():
	get_tree().node_added.connect(watch)

func watch(node:Node):
	if node is BaseButton and not node.button_down.is_connected(press.bind(node)):
		node.button_down.connect(press.bind(node))
		node.pressed.connect(finish.bind(node,true))
		node.button_up.connect(finish.bind(node,false))
		node.mouse_exited.connect(settle.bind(node,Tween.TRANS_CUBIC))
	elif node is ScrollContainer and not node.scroll_started.is_connected(swipe):
		node.scroll_started.connect(swipe)

func press(button:BaseButton):
	held.append(button)
	if button.has_meta("settling"):
		button.get_meta("settling").kill()
	paint(1.0,button)

# `pressed` ngoài lúc giữ là do code phát, không phải người chơi bấm.
func finish(button:BaseButton,clicked:bool):
	if button in held:
		settle(button,Tween.TRANS_ELASTIC if clicked else Tween.TRANS_CUBIC)
		held.erase(button)
		pending += int(clicked)

func swipe():
	for button in held:
		settle(button,Tween.TRANS_CUBIC)

func settle(button:BaseButton,curve:Tween.TransitionType):
	if button in held:
		var tween := button.create_tween().set_trans(curve).set_ease(Tween.EASE_OUT)
		tween.tween_method(paint.bind(button),(1.0-shown(button).offset_transform_scale.x)/depth(button),0.0,0.36)
		button.set_meta("settling",tween)

# Bảng dựng từ prefab đặt nút trong suốt lên hình, khi đó hình mới là thứ nhúc nhích.
static func shown(button:BaseButton) -> Control:
	return button.get_meta("picture",button)

static func depth(button:BaseButton) -> float:
	return minf(0.14,SHRINK/maxf(1.0,maxf(button.size.x,button.size.y)))

# Chỉ đổi hình vẽ: bố cục, vùng chạm, `scale` và `modulate` của bảng giữ nguyên.
static func paint(amount:float,button:BaseButton):
	var node := shown(button)
	node.offset_transform_enabled = amount!=0
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.5,0.5)
	node.offset_transform_scale = Vector2.ONE*(1.0-depth(button)*amount)
	RenderingServer.canvas_item_set_modulate(node.get_canvas_item(),node.modulate*Color.WHITE.lerp(LIGHT,maxf(0.0,amount)))

func take() -> int:
	var count := pending
	pending = 0
	return count
