# Bóng mờ kéo theo một người hoặc quái đang lướt. game tạo và cho chạy, đưa vào cảnh qua khóa trail; cảnh ghi và vẽ.
@abstract
extends RefCounted

@abstract func advance(dt: float) -> void
@abstract func clear() -> void
