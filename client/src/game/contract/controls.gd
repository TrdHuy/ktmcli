# Thao tác của người chơi đi vào, lệnh và bảng đi ra.
@abstract
extends RefCounted

const Touch = preload("touch.gd")
const Order = preload("order.gd")
const View = preload("view.gd")

# Thao tác game nhận. Op không có trong danh sách này thì src/client_app.gd chuyển thẳng cho infra.
# data giữ đúng trường của ui Intent cùng tên.
const HANDLES := [
	# Di chuyển và tư thế
	"navigate_here","world_travel","chat_route","share_location","lock_move","jump","sit","mount",
	# Bản đồ
	"open_map","open_world",
	# Chiến đấu, mục tiêu
	"select_peer","fight","auto_panel","save_auto","hotkey","tree","quick_item",
	# NPC, gian hàng
	"talk_npc","visit_stall",
	# Túi đồ, cường hóa, chế tạo
	"open_bag","inspect_item","use_items","bag_modify","submission","level_up_item","enhance_item","signet_item",
	"crystals","production",
	# Nhân vật, nhiệm vụ
	"profile","preview_pose","book","quest_detail","abandon","agenda",
	# Hoạt động
	"shells","draw","bonus_map",
	# Thiết lập
	"settings","save_settings","outfit",
	# Hướng dẫn người chơi mới
	"guide_next","guide_skip","guide_restart",
]

# Sự kiện chạm, kể cả nhấc tay trên một bảng. false: game không dùng, sự kiện đi tiếp.
@abstract func touch(event: Touch) -> bool
# Mất focus hoặc tạm dừng: nhả mọi ngón, đứng lại.
@abstract func release_all() -> void
@abstract func handle(op: String, data: Dictionary) -> void

# Lệnh cần gửi server, theo thứ tự. Lấy một lần mỗi khung hình, sau step().
@abstract func take_orders() -> Array[Order]
# Bảng cần cập nhật, theo thứ tự. Lấy một lần mỗi khung hình, sau step().
@abstract func take_views() -> Array[View]

# Tiến độ hướng dẫn của nhân vật vừa vào game, src/client_app.gd đọc từ máy; {} khi chưa có. Chưa gọi thì không hiện hướng dẫn.
@abstract func resume_guide(progress: Dictionary) -> void
# Tiến độ cần lưu lại, {} khi không đổi. Lấy một lần mỗi khung hình, sau step().
@abstract func take_guide_progress() -> Dictionary
