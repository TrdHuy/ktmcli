# Phiên với server game: đăng nhập, chọn nhân vật, vào map và mọi gói tin lúc chơi. Mỗi lúc một kết nối.
# Là Node vì mỗi khung hình phải đọc socket. infra add_child đúng một lần, và chỉ infra gọi.
@abstract
extends Node

const Trace = preload("trace.gd")
const Speech = preload("speech.gd")

# Hai phần sống cùng phiên; gọi lại trả cùng một đối tượng.
@abstract func trace() -> Trace
@abstract func speech() -> Speech

# Trước khi đăng nhập. address() là nguồn nội dung kết thúc bằng "/", rỗng khi cấu hình sai.
@abstract func address() -> String
@abstract func set_device(id: String) -> void
# Phiên bản ứng dụng và nội dung để hỏi server có bản mới không, gọi trước khi vào game.
@abstract func set_release(app_version: int, content_version: String) -> void
# Tên danh hiệu và vật phẩm trong gói nội dung, để dựng câu báo và hộp thoại của server.
@abstract func bind_names(titles: Dictionary, items: Dictionary) -> void

# guest, authenticating, servers, roster, creation, creating, entering, loading_region, playing, disconnected,
# reconnecting, lost, role_error, resource_error, loading_villages.
@abstract func phase() -> String
# Đang ở kênh xem bot, kể cả lúc điều khiển bot. Ai giữ nhân vật nằm ở snapshot().spectator.grip.
@abstract func spectating() -> bool
# Bảng trạng thái của khung này. Tin trong bảng chỉ có một lần, nên mỗi khung gọi đúng một lần.
@abstract func snapshot() -> Dictionary
# Bảng nhân vật theo khóa số của server, chỉ đọc. Dành cho trang thử QA; không lấy tin nào khỏi hàng đợi.
@abstract func character() -> Dictionary

# Một thao tác của người chơi; op và trường theo infra/contract/command.gd. Dùng await cho các bước đăng nhập.
# control_take cần thêm ticket (vé điều khiển); nối lại thì thêm watch_ticket. Vé không ghi log.
@abstract func perform(op: String, data: Dictionary) -> void
# Đăng ký, quên mật khẩu, xác thực email. Dùng await; rỗng khi không gọi được.
@abstract func account_request(action: String, fields: Dictionary) -> Dictionary
# true một lần khi server chuyển nhân vật sang máy khác; bên gọi phải perform("reconnect", {}).
@abstract func take_switch() -> bool
# [tài khoản, mật khẩu] vừa đăng nhập được, để lưu trên máy. Đọc một lần, rỗng khi không có. Không ghi log.
@abstract func take_login() -> Array
# Lời nhắc bản cũ của server, đọc một lần.
@abstract func take_version_warning() -> String

# Map server bảo vào mà infra chưa đọc xong; 0 khi không chờ map nào. spawn() là chỗ đứng lúc vào.
@abstract func pending_map() -> int
@abstract func spawn() -> Vector2
# Đọc map xong thì vào chơi. Hỏng: missing khi gói không có trên máy chủ, message và title là câu báo; rỗng thì dùng
# câu mặc định. Dùng await. Không làm gì khi không chờ map nào.
@abstract func finish_region(loaded: bool, missing := false, message := "", title := "") -> void
# Ảnh nền hỏng lúc đang chơi: cắt kết nối, phase thành resource_error với câu này.
@abstract func abandon_region(message: String) -> void

# Dòng thuộc tính ngẫu nhiên của vật phẩm: mã món (khóa 1) -> bảng chỉ số. Món không có hoặc hỏng thì bỏ qua.
@abstract func item_rolls(rows: Array) -> Dictionary
