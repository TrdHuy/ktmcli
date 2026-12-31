# Loa và micro.
@abstract
extends RefCounted

const Command = preload("command.gd")

# Khóa Sound đọc từ bảng trạng thái vẽ của game. Không chép: bảng này có hàng trăm dòng và đổi mỗi khung hình.
const STATE_KEYS := ["voice_owner","skill_sounds","voices","role_status","players","display","voice_pose","action",
	"voice_cycle","fraction","cue","paused_model"]

# Mỗi khung hình khi đã mở nội dung. muted khi nhân vật bị khóa hoặc đang chuyển map.
@abstract func mix(state: Dictionary, muted: bool) -> void
# Mỗi khung hình: nhạc nền theo phase hiện tại. level 0–100.
@abstract func music(delta: float, level: int) -> void
# Một âm giao diện, theo tên trong gói âm. level 0–100. Tên không có thì im.
@abstract func play(sound: String, level: int) -> void

# Tin nhắn thoại (Command.VOICE). Dùng await; trả câu báo lỗi cần hiện, rỗng khi xong. voice_begin trả câu báo
# khi không ghi âm được, và lần đó cũng ra một tin hỏng ở take_recording().
@abstract func voice(command: Command) -> String
# Bản ghi vừa xong, kể cả khi mất micro giữa chừng: {"ready": bool}, false là không ghi được. Mỗi tin đọc một lần;
# rỗng là không có tin.
@abstract func take_recording() -> Dictionary
