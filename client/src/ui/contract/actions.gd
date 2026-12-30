# Thao tác của người chơi, và những gì màn hình đang có.
@abstract
extends RefCounted

const Intent = preload("intent.gd")
const Hit = preload("hit.gd")
const Surface = preload("surface.gd")

# Lấy một lần mỗi khung hình. Thao tác chỉ đổi giao diện (đổi tab, thì thầm, báo thiếu tiền...) ui tự xử lý,
# không đưa ra đây.
@abstract func drain() -> Array[Intent]
# Số nút vừa bấm, để phát tiếng. Lấy một lần mỗi khung hình.
@abstract func take_clicks() -> int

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
