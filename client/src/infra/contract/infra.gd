# infra: mọi thứ đi ra ngoài tiến trình (server game, gói nội dung, âm thanh, thiết bị, trang web chứa game).
# Là Node vì HTTP, âm thanh và bộ hẹn giờ cần nằm trong cây. src/client_app.gd add_child đúng một lần.
# Bốn phần dưới đây sống cùng Infra; gọi lại trả cùng một đối tượng.
@abstract
extends Node

const Connection = preload("connection.gd")
const Content = preload("content.gd")
const Sound = preload("sound.gd")
const Device = preload("device.gd")

@abstract func connection() -> Connection
@abstract func content() -> Content
@abstract func sound() -> Sound
@abstract func device() -> Device
