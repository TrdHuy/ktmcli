# Nền của map đang đứng: ô đi được, vùng khuất, tìm đường trong map và vẽ ô nền.
# Tọa độ là pixel của map, trục Y hướng lên. Là Node2D vì tự vẽ ô nền; game add_child đúng một lần, dưới lớp nhân vật.
@abstract
extends Node2D

# data là map vừa đọc (side, bounds, mask, zones), definition là dòng của map trong bảng maps.
@abstract func configure(data: Dictionary, definition: Dictionary) -> void

# Đi lại
@abstract func walkable(point: Vector2) -> bool
# {origin, target, path}: path là các điểm đi qua, null khi không tới được. actor là chỗ nhân vật đang đứng.
@abstract func journey(origin: Vector2, target: Vector2, actor: Vector2) -> Dictionary
# Như journey() nhưng đích có thể nằm ngoài vùng đi được, dùng cho cần điều khiển.
@abstract func joystick_route(origin: Vector2, target: Vector2) -> Dictionary
# Chỗ đứng cách target một tầm tay, trên đường từ hero tới đó.
@abstract func approach(hero: Vector2, target: Vector2) -> Vector2
# [mask, side, extent] để đưa thẳng vào lớp Ktm*.
@abstract func cells() -> Array
# Vùng khuất: bit 0 của mỗi ô, mỗi hàng side ô.
@abstract func zones() -> PackedByteArray
@abstract func side() -> int

# Ô nền cần có để vẽ vùng area; hero và dt cho biết lúc nào đổi cửa sổ ô quanh nhân vật. Mã ô bắt đầu từ 1.
@abstract func plan(origin: Vector2, area: Rect2, hero: Vector2, dt: float) -> Array
# Trong các ô của plan(), ô nào chưa chạm hai khung nhìn này.
@abstract func margin_tiles(viewport: Rect2, radar: Rect2) -> Array
# Cửa sổ ô quanh nhân vật, 0 trở xuống là chỗ nằm ngoài map. Cùng một mảng tới khi cửa sổ đổi.
@abstract func slots() -> Array
# {slots, visible} của map sắp vào, tính riêng, không đụng map đang vẽ. Rỗng khi thiếu số liệu.
@abstract func entrance(definition: Dictionary, spawn: Vector2, view: Vector2, distance: float) -> Dictionary
@abstract func reset_window() -> void
# Mã ô -> Texture2D, vẽ ở khung này.
@abstract func render(tiles: Dictionary) -> void
@abstract func tiles() -> Dictionary
# Mã ô -> Rect2 trên màn hình của lần plan() gần nhất.
@abstract func positions() -> Dictionary
