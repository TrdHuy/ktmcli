# Nội dung mới của một bảng. PANELS ghi khóa bắt buộc của data, cùng bảng với View của game (test src/tests so hai
# bảng). Ảnh, tên phái, chân dung... ui lấy từ Assets đã nhận ở Screen.open(), không đi kèm data.
# cells của bag, level_up, enhance, signet là {"slots": ô -> món đã ghép tên và ảnh, "capacity", "used"}.
const PANELS := {
	# Chữ và hộp nhỏ
	"notice": ["text"], "confirm": ["prompt"], "gain": ["row"], "reward": ["item"], "wallet": ["labels"],
	"close": ["panel"],
	# Túi đồ và chi tiết món
	"bag": ["cells"], "item": ["card"], "warehouse": ["state"], "submission": ["state","fresh","gift"],
	# Mua bán
	"shop": ["state"], "shop_stock": ["cells"], "tokens": ["catalog"],
	"stall": ["state","limit"], "stall_stock": ["rows"], "trade": ["state"], "trade_stock": ["cells"],
	# Cường hóa, chế tạo
	"level_up": ["result","cells"], "enhance": ["result","cells"], "signet": ["result","cells"],
	"crystals": ["state","opening"], "crafting": ["choices","depth"], "crafting_parts": ["parts"],
	"crafting_status": ["status"],
	# Nhân vật
	"profile": ["attributes"], "profile_gear": ["card","state"], "preview_pose": ["model","poses","glow"],
	"skills": ["state","index","restore"], "skills_confirm": ["intent","group"],
	"hotkeys": ["bindings","changed"], "auto_panel": ["options","choices"], "settings": ["values"], "lock_move": ["locked"],
	"outfit": ["text","loading"],
	# Nhiệm vụ, NPC, thư
	"dialogue": ["state"], "book": ["rows","side"], "book_detail": ["row"], "book_status": ["completed"],
	"agenda": ["day"], "mail": ["state"],
	# Người chơi khác
	"nearby": ["people"], "inspection": ["card"], "team": ["state","cards"], "guild": ["state"],
	# Bản đồ
	"local_map": ["state"], "map_image": ["token","image"], "map_note": ["text"], "world_map": ["token","atlas","art"],
	"chat_place": ["text"], "quest_path": ["route"],
	# Hoạt động
	"shells": ["state","opening"], "draw": ["state","opening"], "rounds": ["state","gear","guide"],
	"prayer": ["state","result","angle","selected"], "prayer_spin": ["angle","selected"],
	"bonus": ["award","missing","gear"], "bonus_progress": ["token","percent","verifying"], "bonus_result": ["token","outcome"],
}

var panel := ""
var data := {}
