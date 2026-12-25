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

# Theo sự kiện chạm: điểm này thuộc về ui hay cảnh.
@abstract func hit(point: Vector2) -> Hit
# Mỗi khung hình, sau Screen.update().
@abstract func surface() -> Surface

# Cho trang web chứa game: tên các màn đang hiện, và phần thêm của chế độ khán giả (chữ, bảng đang mở, tâm các nút).
@abstract func screens() -> Array
@abstract func watch_report() -> Dictionary
