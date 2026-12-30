# ui: màn hình, bảng, nút và hàng đợi thao tác. Không có luật chơi, không gửi lệnh, không đọc file.
# Là Node vì chứa các Control. src/client_app.gd add_child đúng một lần, trên game.
# Ba phần dưới đây sống cùng Ui; gọi lại trả cùng một đối tượng.
@abstract
extends Node

const Screen = preload("screen.gd")
const Panels = preload("panels.gd")
const Actions = preload("actions.gd")

@abstract func screen() -> Screen
@abstract func panels() -> Panels
@abstract func actions() -> Actions

# Chế độ khán giả, gọi trước khi mở nội dung: đủ nút và bảng như lúc chơi, nút làm thay đổi nhân vật thì mờ đi và bấm không
# ra thao tác nào (#237). Theo Frame.watch.grip, ui hiện nút Điều khiển, Hủy hoặc Trả lại cho bot kèm câu trạng thái; grip là
# MINE thì mọi nút dùng được trừ thoát game và đổi nhân vật (KiemTheMobile#295).
@abstract func read_only() -> void
# Rung và giảm chuyển động đã nhớ trên máy, gọi một lần trước khung đầu tiên. Người chơi đổi trong Thiết Lập thì ui áp dụng ngay
# và phát thao tác save_feel.
@abstract func feel(vibration: bool, calm: bool) -> void
# In QA_CHAT_*, QA_PROFILE_*, QA_PICKER_* cho QA, gọi trước khung đầu tiên khi Launch.trace_panels là true.
# Chỉ ghi việc đóng mở, không ghi nội dung chat hay người nhận.
@abstract func trace_panels() -> void
