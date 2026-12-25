# Đăng ký, quên mật khẩu, xác thực email và mã kiểm tra: ba nút bên cạnh ô đăng nhập và bảng của chúng.
# Là Control phủ kín màn hình; phần không có nút thì không chặn chạm.
@abstract
extends Control

# sheet là bộ nút đăng nhập, glyphs là chữ của mã kiểm tra.
@abstract func decorate(sheet: Texture2D, glyphs: Texture2D) -> void
@abstract func layout(view: Vector2) -> void
# true khi bảng đang mở và che cảnh.
@abstract func covering() -> bool

# Đang chờ server thì khóa mọi nút và ô.
@abstract func set_busy(busy: bool) -> void
# Trả lời của server: page (register, recover, replace, local, email, done), error, message, address, seconds, và dữ liệu
# mã kiểm tra. Không có page thì chỉ hiện error.
@abstract func render(result: Dictionary) -> void
# Lấy một lần: access (action, fields).
@abstract func drain() -> Array
