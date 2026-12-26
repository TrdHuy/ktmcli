# Nhật ký đo thời gian [KTMLoadPerf] cho bản debug và QA. Mọi hàm không làm gì khi đo đang tắt.
# Không bao giờ nhận nội dung gói tin, tài khoản hay địa chỉ.
@abstract
extends RefCounted

# Đọc một lần lúc khởi động: query là phần sau "?" của trang web, máy khác tự đọc tham số mở ứng dụng.
@abstract func boot(query: String) -> void
@abstract func enabled() -> bool
# Số hiệu chặng đang đo, 0 khi không có. Việc chạy lâu nhớ số này để không ghi nhầm vào chặng sau.
@abstract func journey() -> int

# startup, login, select_server, enter_game.
@abstract func begin(kind: String) -> void
# Bắt đầu enter_game nếu chưa ở trong chặng đó.
@abstract func ensure_enter() -> void
@abstract func loading(map_id: int) -> void
@abstract func mark(stage: String) -> void
@abstract func finish(result: String) -> void

# Số liệu content đo được trong lúc chuẩn bị: chặng khởi động, chặng đọc map, rồi tổng mạng và giải nén.
@abstract func prepared_boot(journey: int, measure: Dictionary) -> void
@abstract func prepared_region(journey: int, measure: Dictionary) -> void
@abstract func resources(measure: Dictionary) -> void

# Màn che map: lý do còn che, lúc mở, và bước đi đầu tiên sau đó.
@abstract func blocked(reason: String) -> void
@abstract func reveal(hero: Vector2) -> void
@abstract func moved(hero: Vector2) -> void
