# Hậu kỳ của cảnh: lớp phủ sáng theo mức "Hiệu ứng" trong Thiết lập. Chỉ tác động lên cảnh, không đụng tới bảng và nút.
# Là Node vì giữ các khung vẽ trung gian. game add_child đúng một lần.
@abstract
extends Node

# Nơi gắn cảnh, có ngay khi vừa tạo. Suốt đời camera là một đối tượng: đổi mức không dựng lại cảnh, không đổi tọa độ chạm.
@abstract func world() -> CanvasLayer

# Mức hậu kỳ: 0 tắt, 1 thấp, 2 vừa, 3 cao. Gọi mỗi khung hình khi camera đã ở trong cây; mức và cỡ màn không đổi thì
# không làm gì.
@abstract func configure(quality: int) -> void
