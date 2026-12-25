# Phần chạy mỗi khung hình. Thứ tự một khung: step() rồi draw(), mỗi hàm đúng một lần.
@abstract
extends RefCounted

const Data = preload("../../../libs/gamedata/src/module.gd")
const Surface = preload("surface.gd")
const Wanted = preload("wanted.gd")
const Scene = preload("scene.gd")
const Snapshot = preload("snapshot.gd")

# Một lần, khi nội dung sẵn sàng. Chưa open thì không được gọi step, draw.
@abstract func open(assets: Data.Assets) -> void
# Dữ liệu map mới (infra.Content.take_region()), gọi trước step của khung đổi phase.
@abstract func change_region(region: Dictionary) -> void
# Áp tin của khung này, đi, đánh, tự đánh, hoạt cảnh. Lệnh và bảng sinh ra nằm ở Controls.
@abstract func step(delta: float, frame: Data.Frame, surface: Surface) -> Wanted
# Vẽ cảnh với ảnh nền infra vừa đưa (mã ô -> Texture2D) và trả dữ liệu để ui vẽ lớp trên.
@abstract func draw(tiles: Dictionary) -> Scene
# NPC nhiệm vụ cần infra theo dõi, 0 khi không có. Dùng cho Connection.poll() của khung sau.
@abstract func watched_quest() -> int
@abstract func snapshot() -> Snapshot
