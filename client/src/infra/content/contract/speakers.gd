# Loa: tiếng nhân vật chính, tiếng người và quái, tiếng chiêu, âm giao diện và nhạc nền. Mức âm 0–100.
# Là Node vì giữ các AudioStreamPlayer. infra add_child đúng một lần, và chỉ infra gọi.
@abstract
extends Node

# Bảng tên -> AudioStreamWAV từ Library.take(). Đổi bảng thì tiếng nhân vật đang phát dừng.
# rules: phần "am" của am.json trong gói âm giao diện, tên gốc -> tep (khóa của từng biến thể trong
# sounds), gain_db, toi_da, cach_ms, lech_cao_do. Rỗng khi máy chưa có gói âm, lúc đó play() tìm thẳng tên trong sounds.
@abstract func bind(sounds: Dictionary, rules := {}) -> void
@abstract func has(sound: String) -> bool
@abstract func clip(sound: String) -> AudioStreamWAV
# Một âm giao diện. sound là tên gốc: loa tự chọn biến thể, giới hạn số tiếng cùng lúc và khoảng cách giữa hai tiếng cùng
# tên theo rules. Không có tên đó thì im.
@abstract func play(sound: String, level: int) -> void

# Tiếng nhân vật chính: owner đổi thì phát lại từ đầu; cùng pose và cycle thì không phát lại; cue rỗng là im.
@abstract func set_owner_role(id: int) -> void
@abstract func speak(pose: String, cycle: int, cue: String) -> void
@abstract func set_voice_level(level: int) -> void
# Tiếng người và quái quanh đó: mã -> action, first, clip, serial, phase, volume. Mã không còn trong bảng thì tắt tiếng.
@abstract func sync_units(cues: Dictionary, level: int) -> void
# Tiếng chiêu: khóa -> AudioStreamWAV, mỗi khóa phát một lần; rate là số khung hình mỗi giây, thấp quá thì bỏ.
@abstract func play_spells(cues: Dictionary, level: int, rate: float) -> void
@abstract func stop_spells() -> void

# Nhạc. Màn đăng nhập: begin_login() trả số hiệu, 0 khi nhạc đăng nhập đã bật; login_ready() bỏ qua số hiệu cũ.
@abstract func begin_login() -> int
@abstract func login_ready(request: int, clip: AudioStreamWAV) -> void
@abstract func login_playing() -> bool
@abstract func in_login() -> bool
# Nhạc map, null là tắt. keep_login: nhạc đăng nhập còn phát tới attach().
@abstract func change(clip: AudioStreamWAV, keep_login := false) -> void
@abstract func attach(clip: AudioStreamWAV) -> void
@abstract func playing_map() -> bool
# Mỗi khung hình khi đang ở map: chỉnh mức và lặp nhạc.
@abstract func advance(delta: float, level: int) -> void
