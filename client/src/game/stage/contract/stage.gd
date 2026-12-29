# Cảnh người, quái, NPC, cổng, đồ rơi và hiệu ứng: xếp lớp, chạy hoạt cảnh của đám đông và vẽ. Không quyết định ai làm gì.
# Là Node2D vì tự vẽ. game add_child đúng một lần, trên lớp nền.
#
# Một mục trên màn hình (onscreen) là Dictionary: actor, key, pos, depth, tint, title, phase, hostile, portal, và prefs do
# game ghi thêm. Mục sống một khung hình; ui đọc nó để đặt nhãn.
@abstract
extends Node2D

const Trail = preload("trail.gd")

# Ảnh có từ đầu. leader là hoạt cảnh của nhân vật chính, bodies là của người khác, theo tên động tác. add_textures() gộp thêm.
@abstract func load_art(textures: Dictionary, leader: Dictionary, bodies: Dictionary) -> void
@abstract func add_textures(textures: Dictionary) -> void

# --- Đời cảnh ---
# Vào map mới: bỏ mọi mục và hoạt cảnh cũ. playing false thì cảnh trống. gates là các cổng của map, maps là bảng map.
@abstract func enter(playing: bool, gates: Array, maps: Variant) -> void
# Thôi giữ khung vừa vẽ khi rời cảnh.
@abstract func release() -> void
@abstract func live() -> bool
# Đổi mỗi lần enter(); ai nhớ một mục thì phải so số này.
@abstract func generation() -> int

# --- Đám đông ---
# rows theo thứ tự vẽ: [mã, mẫu, tên, x, y, hướng, là quái, ...]. set_rows() mỗi khi server đổi danh sách.
@abstract func set_rows(rows: Array) -> void
@abstract func rows() -> Array
# Quái đang sống và đang ngã: mã -> bảng có point, facing, depth, tint, action, phase, period, left, attack_count,
# animation_serial, row; trail và dash_time khi đang lướt. Cảnh chỉ đọc, và đọc lại mỗi khung.
@abstract func set_monsters(alive: Dictionary, fallen: Dictionary) -> void
# NPC, điểm hái và vùng: mã -> [depth, Color]. Không có trong bảng thì vẽ rõ.
@abstract func set_looks(looks: Dictionary) -> void
# Mã cũ gắn cho quái hoặc NPC khác: bỏ hoạt cảnh đang chạy của mã đó.
@abstract func respawn(id: int, template: int) -> void
@abstract func retire_npc(id: int, template: int) -> void
# NPC quay mặt theo nhân vật một lúc; follow_hero() gọi mỗi khung.
@abstract func watch(id: int, hero: Vector2, now: int) -> void
@abstract func follow_hero(hero: Vector2, now: int) -> void
# Cổng của map: các cổng đang mở, và nhịp mờ dần theo vùng khuất.
@abstract func gates() -> Array
@abstract func tick_gates(now: int, zones: PackedByteArray, side: int) -> void

# --- Mỗi khung hình, theo thứ tự này ---
@abstract func collect(area: Rect2, origin: Vector2) -> void
@abstract func onscreen() -> Array
# Hình còn thiếu của mục đầu tiên: resource, direction, motion, key, generation; rỗng khi đủ hoặc đang chờ. Trả hình bằng
# complete(), clip rỗng là không có.
@abstract func next_clip(display: Array) -> Dictionary
@abstract func complete(request: Dictionary, clip: Dictionary) -> void
@abstract func animate(elapsed: float, display: Array) -> void
# frame là Scene.state của game. Giữ tới lần render() sau.
# frame.scenery là Array các Prop của map, không có khóa này hoặc rỗng thì cảnh vẽ như map thường. Có vật thì:
# - Stage tự bỏ vật ngoài frame.area, và vẽ vật trong cùng danh sách xếp lớp với người, quái, NPC, đồ rơi, hiệu ứng.
# - Mọi mục xếp theo chỗ chân thật (Y của map), không theo depth: depth về 0 khi nhân vật đang đi, sẽ nổi lên trên cây.
#   Hiệu ứng gắn với ai thì theo chân người đó. Bằng nhau thì vật của map nằm sau.
# - Vật lay theo elapsed. Vật có faded thì mờ dần tới Prop.FADED, hết faded thì rõ dần lại.
@abstract func render(frame: Dictionary) -> void
@abstract func frame() -> Dictionary
# Tiếng của mục đang thấy: mã mục -> action, first, phase, clip, volume.
@abstract func sounds(elapsed: float) -> Dictionary
# Hình đang có: key -> clip, để ui biết mục nào đã vẽ được.
@abstract func clips() -> Dictionary

# --- Kiểm trước khi mở màn map ---
# Nhân vật chính của khung vừa vẽ có đủ hình.
@abstract func leader_drawn() -> bool
@abstract func entry_drawn(entry: Dictionary) -> bool
# Hỏi lại hình đã báo là không có. false khi mục này không bị báo thiếu.
@abstract func retry(entry: Dictionary) -> bool

# --- Vũ khí phát sáng. style là bảng glow của gói nội dung, id 0 là nhân vật chính ---
# Đổi đồ ở khung frame thì tính lại từ đầu; ra khỏi màn hình thì giữ nhịp; rời cảnh thì bỏ.
@abstract func reload_glow(id: int, frame: int) -> void
@abstract func keep_glow(id: int, style: Dictionary, prefs: Array) -> void
@abstract func forget_glow(id: int) -> void
# Dữ liệu vẽ sẵn cho bảng xem nhân vật: material, frames. Rỗng khi không phát sáng.
@abstract func glow_preview(poses: Array, style: Dictionary) -> Dictionary
