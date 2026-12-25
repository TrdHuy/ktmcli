# Micro và phát lại tin nhắn thoại, tối đa 10 giây.
# Là Node vì giữ AudioStreamPlayer. infra add_child đúng một lần, và chỉ infra gọi.
@abstract
extends Node

# false khi máy không ghi được. Quyền micro do bên gọi xin trước.
@abstract func record() -> bool
@abstract func recording() -> bool
# Đang ghi mà micro không còn mở: hết 10 giây hoặc ứng dụng vừa bị ẩn.
@abstract func interrupted() -> bool
# false khi không ghi được gì.
@abstract func stop() -> bool
# Bản ghi đã nén, rỗng khi chưa có.
@abstract func result() -> PackedByteArray
# Nghe lại bản vừa ghi, và phát tin nhận được.
@abstract func preview() -> void
@abstract func play(audio: PackedByteArray) -> void
@abstract func release() -> void
