# flow: quyết định phiên. Thao tác nào được phép ở phase nào, khi nào hỏi người chơi, chữ trong hộp thoại hệ thống.
# Không vẽ, không gọi mạng, không đọc file.
@abstract
extends RefCounted

const Data = preload("../../../libs/gamedata/src/module.gd")
const Accounts = preload("accounts.gd")
const Setup = preload("setup.gd")
const Plan = preload("plan.gd")
const Verdict = preload("verdict.gd")
const Dialog = preload("dialog.gd")

# Một lần lúc mở game.
@abstract func start(setup: Setup) -> Plan

# Mỗi thao tác từ ui đi qua đây trước khi tới game hoặc infra. Đang xem bot thì chỉ cho thao tác xem tại chỗ (#237)
# và control_take, control_return. Frame.watch.grip là MINE thì cho mọi thao tác trong game, trừ đăng nhập, đổi nhân vật và
# thoát game (KiemTheMobile#295).
@abstract func decide(op: String, data: Dictionary) -> Verdict

# Mỗi khung hình, sau Connection.poll(). failed_pack là số hiệu gói tải lỗi lúc đang chơi, 0 khi không có.
# Đổi phase, bước chờ đăng nhập, lỗi, kết thúc xem bot đều thành hộp thoại ở take_dialogs().
@abstract func observe(frame: Data.Frame, failed_pack: int) -> void
# Server nhắc bản cũ: hiện một lần, xong thì thoát game.
@abstract func warn_version(text: String) -> void

# Hộp thoại cần hiện hoặc cần đóng, theo thứ tự. Lấy một lần mỗi khung hình.
@abstract func take_dialogs() -> Array[Dialog]

# Đăng ký, quên mật khẩu, đổi mật khẩu.
@abstract func accounts() -> Accounts
