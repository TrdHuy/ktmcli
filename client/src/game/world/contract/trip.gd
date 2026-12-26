# Tự tìm đường qua nhiều map: tuyến đi, chờ cổng, dùng vật phẩm hoặc NPC truyền tống. Mỗi lúc một chuyến.
# Không tự gửi lệnh: tick() trả bước kế tiếp để game làm.
@abstract
extends RefCounted

const Ground = preload("ground.gd")

# links là bảng travel trong gói nội dung. Chưa có bảng thì ready() là false và không start() được.
@abstract func configure(links: Dictionary) -> void
@abstract func ready() -> bool
# Các map của một nhóm nơi đến, rỗng khi không có nhóm này.
@abstract func group(name: String) -> Array

# Đi từ here tới map gần nhất trong goals; npc là NPC cần gặp ở đó, 0 khi chỉ cần tới nơi. goods là đồ trong túi.
# Trả {} khi có đường, {"warning": câu báo} khi không. Chuyến cũ bị bỏ.
@abstract func start(goods: Array, here: int, goals: Array, npc: int) -> Dictionary
@abstract func stop() -> void
@abstract func active() -> bool
# Mã các map trên tuyến, kể cả map đầu. Chỉ đọc.
@abstract func path() -> Array
# Tới map cuối thì đi tới điểm này thay cho NPC.
@abstract func set_target(point: Vector2) -> void
# Đã dùng cổng hoặc NPC, chờ server đổi map.
@abstract func transferring() -> bool

# Gọi mỗi khung. goods là đồ trong túi, busy khi nhân vật đang đi hoặc đang đánh. Trả một trong:
# {} chờ; walk hoặc step (đi tới điểm); goal, item, use_npc (truyền tống); npc hoặc destination (tới nơi); warning (bỏ chuyến).
@abstract func tick(goods: Array, here: int, hero: Vector2, busy: bool, now: float) -> Dictionary
# Lần tick() vừa rồi có xét tuyến.
@abstract func advanced() -> bool

# Đổi map: entering() lúc bắt đầu vào, entered() khi server xác nhận nhân vật role đã vào map here.
@abstract func entering(role: int, now: float) -> void
@abstract func entered(here: int, role: int, now: float) -> void
# Số lần thử của lệnh qua cổng đang chờ, 0 khi không chờ cổng này. Gửi kèm lệnh để nhận đúng câu từ chối.
@abstract func request_id(here: int, goal: int) -> int
# Server từ chối: id và goal của câu trả lời.
@abstract func rejected(here: int, reply: Dictionary, now: float) -> void
# Đoạn đường đầu tiên nếu bước kế tiếp là đi bộ; chỉ xem, không đổi chuyến đi.
@abstract func first_steps(ground: Ground, here: int, hero: Vector2) -> Array

# In từng bước ra nhật ký cho QA.
@abstract func trace() -> void
