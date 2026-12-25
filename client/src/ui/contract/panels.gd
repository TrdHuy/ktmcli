# Bảng và hộp thoại, theo sự kiện.
@abstract
extends RefCounted

const PanelView = preload("panel_view.gd")
const Dialog = preload("dialog.gd")
const AccountPage = preload("account_page.gd")

# Cập nhật hoặc mở một bảng (PanelView.PANELS). Bảng đang đóng mà View chỉ là cập nhật thì bỏ qua.
@abstract func show(view: PanelView) -> void
# Dòng chữ báo nhanh. Trước khi vào game thì hiện ở dòng gợi ý.
@abstract func notice(text: String) -> void
@abstract func dialog(dialog: Dialog) -> void
# Trang đăng ký, quên mật khẩu.
@abstract func account(page: AccountPage) -> void
# Điền sẵn tài khoản đã lưu. available false thì ẩn ô "nhớ tài khoản".
@abstract func prefill(user: String, password: String, available: bool) -> void
# Bản ghi âm vừa xong, nguyên tin của Sound.take_recording(): ready false thì không nghe lại, không gửi được. Câu báo
# lỗi đi riêng ở notice().
@abstract func recording(clip: Dictionary) -> void
