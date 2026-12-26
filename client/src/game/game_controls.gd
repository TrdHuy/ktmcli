# Hàng đợi thao tác vào, lệnh và bảng ra. Thao tác nằm chờ tới step() cùng khung, nên lệnh ra đúng thứ tự người chơi bấm
# và trước tin mới của server.
extends "contract/controls.gd"

var desk
var gestures

func touch(event:Touch) -> bool:
	return gestures.touch(event)

func release_all():
	gestures.release_all()

func handle(op:String,data:Dictionary):
	if desk.opened and op in HANDLES:
		# Các phần đọc cả thao tác, và có phần gửi lại đúng thao tác đó cho ui (skills_confirm), nên data phải kèm op.
		desk.intents.append([op,data.merged({"op":op},true)])

func take_orders() -> Array[Order]:
	return desk.take_orders()

func take_views() -> Array[View]:
	return desk.take_views()
