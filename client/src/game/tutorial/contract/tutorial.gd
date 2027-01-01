# Chọn lời chỉ dẫn theo kịch bản và nhớ tiến độ. Không vẽ, không gửi lệnh, không đọc file.
@abstract
extends RefCounted

const Data = preload("../../../../libs/gamedata/src/module.gd")
const Sight = preload("sight.gd")
const Scenario = preload("scenario.gd")

# Một lần, khi nội dung sẵn sàng. scenario là Assets.guides.
@abstract func open(scenario: Dictionary) -> void
# Khi vào game bằng một nhân vật: Hero.guide_progress lần đầu khác null, {} khi máy chưa có. Trước lần gọi này step() trả null.
@abstract func resume(progress: Dictionary) -> void
# Rời game hoặc đổi nhân vật.
@abstract func close() -> void
# Mỗi khung hình. null khi không có gì để chỉ. Cùng một bước thì trả cùng một đối tượng.
@abstract func step(sight: Sight) -> Data.Cue
# Người chơi bấm "Tiếp"; id là Cue.id lúc bấm, khác bước đang hiện thì bỏ.
@abstract func next(id: String) -> void
# Người chơi bấm nút hướng dẫn trong một bảng: chạy từ đầu các bước có điều kiện "started" mang tên này, không đổi skipped().
# Trong lúc đó các phần khác không hiện. false khi kịch bản không có bước nào như vậy.
@abstract func start(name: String) -> bool
# Bỏ qua mọi hướng dẫn tới khi restart(). Đang trong lượt của start() thì chỉ dừng lượt đó.
@abstract func skip() -> void
# Bật lại: quên các bước đã xem và chỉ tiếp từ nhiệm vụ đang làm. Dùng được cho cả nhân vật cũ.
@abstract func restart() -> void
@abstract func skipped() -> bool
# Tiến độ mới cần lưu, thành lệnh save_guide; {} khi chưa đổi từ lần lấy trước: {"skipped": bool, "seen": {id bước: số lần xong}}.
@abstract func take_progress() -> Dictionary
