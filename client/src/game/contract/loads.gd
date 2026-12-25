# Dữ liệu game cần tải. game không chờ: đưa phiếu ra, nhận lại khi có, và tự bỏ phiếu đã cũ.
@abstract
extends RefCounted

const Load = preload("load.gd")

# Lấy mỗi khung hình, sau draw(). Phiếu ROLLS nên trả lời ngay trong khung.
@abstract func take() -> Array[Load]
# data rỗng là tải không được.
@abstract func complete(load: Load, data: Dictionary) -> void
