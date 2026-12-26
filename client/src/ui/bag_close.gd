extends Button
# Nút đóng túi: vùng chạm và hình là hai nút lồng nhau như prefab. Hiệu ứng nhấn ở press_effect.gd, chung với mọi nút.

var graphic := Button.new()

func _ready():
	flat = true
	graphic.text = "Đóng"
	graphic.focus_mode = Control.FOCUS_NONE
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(graphic)
