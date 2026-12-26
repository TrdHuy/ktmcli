# Gói nội dung trên máy: kiểm và tải bản mới, mở gói, đọc ảnh, map và âm thanh. Nơi duy nhất ghi user://content.
# Là Node vì tải HTTP. infra add_child đúng một lần, và chỉ infra gọi.
@abstract
extends Node

# Kiểm nội dung. settings gồm origin (kết thúc bằng "/") và app_version. measure là bảng nhận số liệu đo, null khi không đo.
# Dùng await; hỏi người chơi thì dừng ở phase confirm tới khi answer(). Tiến độ và kết quả đọc ở status().
@abstract func start(settings: Dictionary, measure: Variant) -> void
@abstract func answer(accepted: bool) -> bool
# phase (idle, checking, confirm, cancelled, "loading <gói>", config, ready, error), version, reason, và tiến độ tải.
@abstract func status() -> Dictionary
# Phiên bản đang dùng, rỗng khi chưa có.
@abstract func version() -> String
@abstract func app_version() -> int
# Bảng dữ liệu và ảnh dùng chung, lấy đúng một lần khi phase là ready. peek() xem mà không lấy, rỗng khi đã lấy.
@abstract func take() -> Dictionary
@abstract func peek() -> Dictionary

# Ảnh theo màn: tên ảnh -> Texture2D.
@abstract func first_screen(app_version: int) -> Dictionary
@abstract func login_art() -> Dictionary
@abstract func welcome_art() -> Dictionary
# Màn chọn nhân vật; animated kèm hoạt cảnh. Ảnh giữ trong bộ nhớ tới release_roster().
@abstract func roster_art(animated: bool) -> Dictionary
@abstract func release_roster() -> void

# --- Map. Mỗi lúc một map đang mở ---
# Đọc map: definition là dòng của map trong bảng maps, progress là bảng tiến độ ghi tại chỗ. Dùng await.
# Rỗng khi hỏng, câu báo ở progress.map_error và progress.map_title.
@abstract func load_region(id: int, definition: Dictionary, progress: Dictionary) -> Dictionary
# Vào lại map đang mở: chỉ chuẩn bị nhạc. Dùng await.
@abstract func prepare_region(id: int, progress: Dictionary) -> void
# Có việc tải khác đang chạy; load_region() lúc này trả rỗng.
@abstract func busy() -> bool
# Bỏ hình nhân vật và quái của map cũ, hủy việc đọc chúng.
@abstract func retire_scene() -> void
# Còn hình nào của cảnh đang đọc.
@abstract func reading_scene() -> bool
# Ảnh thu nhỏ của map. Dùng await; null khi không có.
@abstract func preview(id: int, measure: Variant) -> Texture2D

# Ô nền của map đang mở. slots là cửa sổ ô quanh nhân vật, 0 là chỗ nằm ngoài map; giữ nguyên mảng thì không đổi cửa sổ.
@abstract func focus(slots: Array) -> void
# Đọc trước một ô trong cửa sổ, mỗi khung gọi một lần.
@abstract func prefetch() -> void
# Lần lượt lấy ô chưa đọc trong cửa sổ, 0 khi hết; left_tiles() là số ô còn lại.
@abstract func next_tile() -> int
@abstract func left_tiles() -> int
# Đọc và kiểm một ô trước khi mở màn. Dùng await; false là gói hỏng.
@abstract func prepare_tile(id: int, onscreen: bool) -> bool
# Mã ô -> Texture2D. margin là các ô sát màn hình, chỉ giải mã khi rảnh.
@abstract func tiles(ids: Array, margin: Array) -> Dictionary
# Mã ô vừa đọc hỏng, 0 khi không có.
@abstract func failed_tile() -> int
@abstract func clear_tiles() -> void

# --- Theo yêu cầu của cảnh và bảng. Dùng await; rỗng khi không có ---
@abstract func unit_clip(resource: String, direction: int, motion: String) -> Dictionary
@abstract func layers(request: Dictionary) -> Dictionary
@abstract func spell_clip(id: int, phase: String, direction: int) -> Dictionary
@abstract func cast_sound(name: String) -> Dictionary
@abstract func music(key: String) -> AudioStreamWAV
@abstract func outfit() -> Dictionary
@abstract func world_pack() -> Dictionary
# Ảnh bản đồ thế giới của gói này, đọc tại chỗ; giữ trong bộ nhớ tới release_world().
@abstract func world_art(pack: Dictionary) -> Dictionary
@abstract func release_world() -> void

# Gói hình tải lỗi lúc đang chơi: số hiệu câu hỏi thử lại, 0 khi không có.
@abstract func failed_pack() -> int
@abstract func retry_pack(serial: int) -> void

# Quà tải bản đồ: danh sách map còn thiếu, và tải một map. Dùng await; download trả câu báo lỗi, rỗng khi xong.
@abstract func bonus_listing(maps: Dictionary) -> Dictionary
@abstract func bonus_download(id: int, progress: Dictionary) -> String
@abstract func cancel_bonus() -> void

# Trang web bản debug: bộ nhớ đệm lớn nhất đã dùng, cho trang thử QA. Rỗng trên máy khác.
@abstract func buffer_report() -> Dictionary
