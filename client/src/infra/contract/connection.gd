# Phiên với server game, hoặc kênh xem bot trên web (#237).
@abstract
extends RefCounted

const Data = preload("../../../libs/gamedata/src/module.gd")
const Command = preload("command.gd")

# Gọi đúng một lần mỗi khung hình, kể cả khi chưa đăng nhập. Tin trong Frame.events đã được lấy khỏi hàng đợi,
# gọi lần hai trong cùng khung là mất tin. watched_quest là NPC nhiệm vụ cần theo dõi, 0 khi không có.
# Đối tượng trả về dùng lại được ở khung sau (xem libs/gamedata/src/contract/frame.gd).
@abstract func poll(watched_quest: int) -> Data.Frame

# Gửi một lệnh trong game (Command.PLAY). Không chờ; lỗi hiện ở Frame của khung sau. Không ở trong game, hoặc đang
# xem bot, thì bỏ qua.
@abstract func send(command: Command) -> void

# Một bước đăng nhập hoặc chọn nhân vật (Command.ENTRY). Dùng await; trả phase khi bước đó xong.
@abstract func enter(command: Command) -> String

# Đăng ký, quên mật khẩu, xác thực email. Dùng await; trả bảng trả lời của SDK, rỗng khi không gọi được.
@abstract func account(action: String, fields: Dictionary) -> Dictionary

# Vào chế độ khán giả. Chỉ gọi khi phase là guest. Sau lệnh này send, enter, account không gửi gì nữa.
# Vé chỉ đi vào giao thức con của WebSocket; không ghi log.
@abstract func watch(route: String, ticket: String) -> void
