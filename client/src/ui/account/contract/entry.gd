# Màn đăng nhập, chọn nhân vật và tạo nhân vật. Mỗi lúc một màn.
# Là Control; ui đặt nó trên cảnh nền đăng nhập. Ẩn đi thì tự xóa chữ đã gõ và trả ảnh về bộ nhớ.
@abstract
extends Control

enum Screen { NONE, LOGIN, SELECT, CREATE }

# Ảnh: sheet là bộ nút đăng nhập, logo đổi theo gói nội dung.
@abstract func decorate(sheet: Texture2D) -> void
@abstract func set_logo(logo: Texture2D) -> void
@abstract func logo() -> Texture2D
# Ảnh màn nhân vật (skins, clips, sheets như Screen.Art.ROSTER). Có hiệu lực ở lần show_phase() sau.
@abstract func set_roster_art(art: Dictionary) -> void
@abstract func set_factions(factions: Dictionary) -> void
@abstract func layout(view: Vector2) -> void

# Đổi màn theo phase của phiên. choices là các nhân vật; villages là [{id, label}] của màn tạo.
@abstract func show_phase(phase: String, choices: Array, villages: Array) -> void
# Hiện khung chọn nhân vật khi danh sách chưa tới. false khi khung đã mở hoặc skins không đủ ảnh.
@abstract func show_waiting_roster(skins: Dictionary) -> bool
# Đang nối tới server thì cất ô đăng nhập, giữ nguyên màn.
@abstract func hide_login() -> void
# Màn người chơi đang thấy, NONE khi bị ẩn hoặc che.
@abstract func screen() -> Screen

# Tài khoản. Không ghi log. offer_remember: có ô "nhớ tài khoản" hay không.
@abstract func offer_remember(available: bool) -> void
@abstract func prefill(user: String, password: String) -> void
@abstract func clear_credentials() -> void
# Tài khoản vừa bị xóa khỏi máy: ô đăng nhập đang chứa đúng tên này thì xóa trống cả tên và mật khẩu, tên khác thì giữ nguyên.
@abstract func forget(user: String) -> void

# Hộp báo khi chọn nhân vật sai: title, content, ok, cancel, welcome, selection. has_error() xem, take_error() lấy một lần.
@abstract func has_error() -> bool
@abstract func take_error() -> Dictionary
# Thao tác của người chơi, lấy một lần: login (user, password, remember), select (index), create (nickname, sex, village),
# new_role, role_back, role_exit, leave.
@abstract func drain() -> Array
