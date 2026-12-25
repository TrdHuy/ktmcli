# Tin nhắn thoại qua dịch vụ riêng. Âm thanh là byte đã nén; việc ghi và phát ở content.
@abstract
extends RefCounted

# Mở theo cấu hình server khi vào chơi, đóng khi rời. Đổi trạng thái thì mọi việc đang chờ bị bỏ.
@abstract func open(active: bool) -> void
# Tải lên rồi gửi tin vào kênh chat. Dùng await; trả câu báo cho người chơi, rỗng khi phiên đã đổi trong lúc chờ.
@abstract func send(to: String, channel: int, audio: PackedByteArray) -> String
# Dùng await; trả {"audio": PackedByteArray} hoặc {"notice": câu báo lỗi}, rỗng khi phiên đã đổi trong lúc chờ.
@abstract func receive(id: String) -> Dictionary
