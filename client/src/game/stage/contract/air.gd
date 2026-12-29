# Khói, quầng đèn và cánh hoa rơi. Là Node2D vì tự vẽ; game add_child đúng một lần, trên Stage.
# Hình vẽ sẵn trong client, gói nội dung chỉ cho vị trí. Chưa open() hoặc đã close() thì không vẽ gì.
@abstract
extends Node2D

# Khóa của bảng open() nhận, vị trí là pixel của map, trục Y hướng lên: smoke và lamps là PackedVector2Array,
# petals là PackedVector3Array (x, y, bán kính).
const KEYS := ["smoke","lamps","petals"]
# Số hình nhiều nhất vẽ trong một khung hình. Hết chỗ thì bớt cánh hoa trước, rồi tới khói.
const MAX_DRAWN := 120

@abstract func open(places: Dictionary) -> void
@abstract func close() -> void
# Mỗi khung hình. origin là chỗ của điểm (0, 0) trên màn hình, area là vùng màn hình cần vẽ.
@abstract func render(origin: Vector2, area: Rect2, seconds: float) -> void
