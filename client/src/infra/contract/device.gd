# Máy đang chạy và trang web chứa game. Khác biệt giữa Android, iOS, web, Win32 và Linux dừng ở đây.
@abstract
extends RefCounted

const Launch = preload("launch.gd")
const Observation = preload("observation.gd")

# Đọc một lần lúc khởi động.
@abstract func launch() -> Launch
# Tài khoản đã lưu để điền sẵn: user, password. Rỗng khi máy không hỗ trợ hoặc chưa lưu. Không ghi log.
@abstract func saved_account() -> Dictionary
# Lề tai thỏ tính theo bề rộng màn hình của game. 0 ngoài điện thoại.
@abstract func margin(width: float) -> float
# Rung một nhịp. Máy không rung được thì bỏ qua.
@abstract func vibrate(milliseconds: int) -> void
# Nhớ hai cài đặt cho lần mở sau, đọc lại ở Launch. Máy không ghi được thì bỏ qua.
@abstract func save_feel(vibration: bool, calm: bool) -> void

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
