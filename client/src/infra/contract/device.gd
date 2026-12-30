# Máy đang chạy và trang web chứa game. Khác biệt giữa Android, iOS, web, Win32 và Linux dừng ở đây.
@abstract
extends RefCounted

const Launch = preload("launch.gd")
const Observation = preload("observation.gd")

# Đọc một lần lúc khởi động.
@abstract func launch() -> Launch
# Tài khoản đã lưu để điền sẵn: user, password. Rỗng khi máy không hỗ trợ hoặc chưa lưu. Không ghi log.
@abstract func saved_account() -> Dictionary
# Tiến độ hướng dẫn của một nhân vật, chỉ nhớ trên máy này (KiemTheMobile#437). infra tự tách theo server. {} khi chưa có, file hỏng
# hoặc máy không ghi được.
@abstract func guide_progress(role: int) -> Dictionary
@abstract func save_guide_progress(role: int, progress: Dictionary) -> void
# Lề tai thỏ tính theo bề rộng màn hình của game. 0 ngoài điện thoại.
@abstract func margin(width: float) -> float

# Bài đo hiệu năng trên máy thử: bật tắt, và số đang dùng (actors, window).
@abstract func toggle_trial() -> void
@abstract func trial() -> Dictionary
# Sau mỗi khung hình đã vẽ. Lần đầu báo mốc VILLAGE_READY.
@abstract func frame_drawn() -> void
# Mốc đo thời gian vào game; không làm gì khi không bật đo. detail là vị trí, lý do chặn... tùy mốc.
@abstract func mark(step: String, detail: Variant) -> void

# Web bản debug: đến lúc báo trạng thái cho trang chứa game chưa. false trên máy khác.
@abstract func observe_due(login_visible: bool) -> bool
@abstract func observe(state: Observation) -> void
