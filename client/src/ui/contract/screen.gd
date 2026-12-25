# Phần chạy mỗi khung hình và các màn trước khi vào game.
@abstract
extends RefCounted

const Data = preload("../../../libs/gamedata/src/module.gd")
const Scene = preload("scene.gd")

# Ảnh theo màn: khởi động, cấu hình, đăng nhập, chọn và tạo nhân vật.
enum Art { FIRST, CONFIG, LOGIN, ROSTER_WAIT, ROSTER, WELCOME }

# Mỗi khung hình, sau Connection.poll(). Theo Frame.update khi đang khởi động, theo Frame.phase khi đã open.
# Bảng chỉ hiện dữ liệu server (gia tộc, bang, thư mời, xếp hạng, chat...) đọc thẳng Frame ở đây.
@abstract func update(delta: float, frame: Data.Frame) -> void
# true khi màn khởi động đang giữ lại cho người chơi kịp thấy 100% hoặc cấu hình; chưa được open.
@abstract func holding() -> bool
# Một lần, khi nội dung sẵn sàng và holding() là false. Chuyển sang màn đăng nhập.
@abstract func open(assets: Data.Assets) -> void
# art rỗng: trả ảnh của màn đó. Ảnh tới khi màn đang hiện thì vẽ lại ngay.
@abstract func decorate(kind: Art, art: Dictionary) -> void

# Mỗi khung hình. margin là lề tai thỏ.
@abstract func layout(view: Vector2, margin: float) -> void
# Mỗi khung hình khi đã open: HUD, nhãn trên đầu, radar, bản đồ, mục tiêu.
@abstract func draw(scene: Scene) -> void
