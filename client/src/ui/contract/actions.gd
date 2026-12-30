# Thao tác của người chơi, và những gì màn hình đang có.
@abstract
extends RefCounted

const Intent = preload("intent.gd")
const Hit = preload("hit.gd")
const Surface = preload("surface.gd")

# Tên âm giao diện, trùng tên trong gói âm. "click" là tiếng bấm có từ trước, dùng khi máy chưa có gói âm.
const SOUNDS := ["click","jade_click","antique_metal","paper_touch","brush_stroke","sword_whoosh","qi_release","jade_chime",
	"wooden_knock","golden_shimmer","seal_impact","silk_whoosh","energy_recharge"]

# Lấy một lần mỗi khung hình. Thao tác chỉ đổi giao diện (đổi tab, thì thầm, báo thiếu tiền...) ui tự xử lý,
# không đưa ra đây.
@abstract func drain() -> Array[Intent]
# Âm cần phát trong khung này, theo thứ tự xảy ra, tên lấy từ SOUNDS. Lấy một lần mỗi khung hình, rỗng là im.
# Một việc chỉ báo một lần: giữ nút, tự đánh và vẽ lại màn hình không báo thêm. Chưa có gói âm thì chỉ báo "click" cho nút.
@abstract func take_sounds() -> PackedStringArray
# Số mili giây cần rung trong khung này, 0 là không rung. Lấy một lần mỗi khung hình. Người chơi tắt rung thì luôn là 0.
@abstract func take_vibration() -> int

# Điểm này thuộc về ui hay cảnh. Chỉ gọi trong _input hoặc _unhandled_input của chính sự kiện chạm đó: nhấn, kéo và nhấc
# có luật khác nhau, và ui là con của bên gọi nên đã thấy sự kiện trước.
@abstract func hit(point: Vector2) -> Hit
# Mỗi khung hình, sau Screen.update() và drain(), ngay trước Simulation.step(). Giữa hai việc đó người chơi không bấm
# được gì, nên bảng game cập nhật trong khung này đúng là bảng đang mở.
@abstract func surface() -> Surface

# Cho trang web chứa game: tên các màn đang hiện, và phần thêm của chế độ khán giả (chữ, bảng đang mở, tâm các nút, ai
# đang điều khiển).
@abstract func screens() -> Array
@abstract func watch_report() -> Dictionary
