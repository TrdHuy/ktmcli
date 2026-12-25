# game: mô phỏng, vẽ cảnh và luật chơi phía client. Không gọi mạng, không đọc file, không biết ui có những bảng nào
# ngoài tên trong View.PANELS.
# Là Node vì tự vẽ cảnh. src/client_app.gd add_child đúng một lần, dưới ui.
# Ba phần dưới đây sống cùng Game; gọi lại trả cùng một đối tượng.
@abstract
extends Node

const Simulation = preload("simulation.gd")
const Controls = preload("controls.gd")
const Loads = preload("loads.gd")

@abstract func simulation() -> Simulation
@abstract func controls() -> Controls
@abstract func loads() -> Loads

# Chế độ khán giả, gọi trước open(). Từ đó Controls.take_orders() luôn rỗng: không đi, không đánh, không tự dùng
# thuốc. Bảng Túi đồ, Nhân vật, Kỹ năng và chi tiết món mở tại chỗ từ dữ liệu bot đã nhận (#237).
@abstract func watch() -> void
# In nhật ký từng bước chuyển map cho QA, gọi trước open() khi Launch.trace_portals là true.
@abstract func trace_portals() -> void
