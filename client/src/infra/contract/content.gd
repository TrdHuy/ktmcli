# Gói nội dung: tải, kiểm, mở và đọc ảnh. Không có đường vào user:// hay HTTP nào khác ngoài phần này.
@abstract
extends RefCounted

const Data = preload("../../../libs/gamedata/src/module.gd")
const Job = preload("job.gd")
const Tiles = preload("tiles.gd")

# Ảnh theo màn. FIRST và LOGIN có ngay từ gói trong máy; ROSTER_WAIT là ROSTER không kèm hoạt cảnh.
# CONFIG là thanh tiến độ của màn cấu hình (map_track, map_fill, map_handle), có từ lúc Frame.update.phase là ready.
enum Art { FIRST, CONFIG, LOGIN, ROSTER_WAIT, ROSTER, WELCOME }

# Bắt đầu (hoặc thử lại) kiểm nội dung. origin rỗng thì báo lỗi, không tự chọn server khác.
# Tiến độ đọc ở Frame.update.
@abstract func start(origin: String, app_version: int) -> void
# Trả lời câu hỏi "có tài nguyên cần tải". false khi không có câu hỏi nào đang chờ.
@abstract func answer(accepted: bool) -> bool

# Chỉ gọi một lần, khi Frame.update.phase là ready.
@abstract func take_assets() -> Data.Assets
# Ảnh của một màn: tên ảnh -> Texture2D; ROSTER có thêm clips và sheets.
# app_version chỉ FIRST đọc: màn đầu hiện trước start(), gói trong máy phải hợp với phiên bản này.
@abstract func art(kind: Art, app_version := 0) -> Dictionary
# Trả ảnh ROSTER về bộ nhớ khi rời màn chọn nhân vật.
@abstract func release_art(kind: Art) -> void

# Dữ liệu map vừa tải (id, markers, bảng va chạm...). Lấy một lần khi phase vào playing hoặc lost.
@abstract func take_region() -> Dictionary
# Ảnh nền cần có trước khi mở màn map: slots, visible. Gọi khi Frame.link.loading có region.
@abstract func plan_entrance(plan: Dictionary) -> void
# Mỗi khung hình: ảnh nền đang thấy, mã ô -> Texture2D. Rỗng khi map trên màn khác map đang mở.
@abstract func tiles(want: Tiles) -> Dictionary

# Tải theo yêu cầu. Dùng await; trả bảng rỗng khi không có dữ liệu. Việc đọc tại chỗ (ROLLS) trả ngay.
@abstract func load_job(job: Job) -> Dictionary
# Thôi việc tải tặng thưởng đang chạy (đóng bảng, rời game).
@abstract func cancel_bonus() -> void
# Trả ảnh bản đồ thế giới về bộ nhớ.
@abstract func release_world() -> void

# Gói tải lỗi lúc đang chơi: số hiệu câu hỏi thử lại, 0 khi không có.
@abstract func failed_pack() -> int
@abstract func retry_pack(serial: int) -> void
# Lời nhắc bản cũ của server, đọc một lần; rỗng khi không có.
@abstract func take_version_warning() -> String
