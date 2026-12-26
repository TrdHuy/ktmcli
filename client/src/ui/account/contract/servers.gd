# Màn chọn máy chủ. Là Control phủ kín màn hình.
@abstract
extends Control

@abstract func decorate(sheet: Texture2D) -> void
@abstract func layout(view: Vector2) -> void
# data: servers là các nhóm máy chủ, recent là mã máy chủ vừa chơi, -1 khi chưa có. Mở lại từ đầu mỗi lần gọi.
@abstract func open(data: Dictionary) -> void
# Lấy một lần: server (id), back_login.
@abstract func drain() -> Array
