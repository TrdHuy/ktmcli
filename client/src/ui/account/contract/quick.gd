# Thẻ "Tài khoản nhanh" cạnh ô đăng nhập (KiemTheMobile#433). Là Control; ui ẩn hiện nó cùng màn đăng nhập.
@abstract
extends Control

@abstract func layout(view: Vector2) -> void
# rows theo Link.saved. Rỗng thì vẫn hiện thẻ với một dòng thêm tài khoản.
@abstract func show_accounts(rows: Array, factions: Dictionary) -> void
# Đang đăng nhập bằng user: dòng đó hiện vòng chờ, mọi dòng khác khóa. Rỗng là hết chờ, kể cả khi lỗi hoặc quá giờ: bấm lại được.
@abstract func set_waiting(user: String) -> void
# Lấy một lần: login_saved (user) khi dòng có ready; type_password (user) khi máy không giữ mật khẩu, ui điền tên rồi chờ người chơi gõ;
# add_account; forget_account (user), ui hỏi lại trước khi chuyển đi.
@abstract func drain() -> Array
