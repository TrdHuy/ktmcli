# Nội dung mới của một bảng. PANELS ghi khóa luôn có trong data của từng bảng.
#
# data giữ Dictionary vì mỗi bảng có hình dạng riêng và phần lớn giá trị đi thẳng từ gói nội dung. Hình dạng bên trong
# giữ đúng như các hàm game đang trả cho main.gd; đợt 4 đặt kiểu riêng khi tách module con.
#
# Bảng có tên ở đây thì ui chỉ vẽ theo View. Bảng khác (tổ đội xin vào, gia tộc, bạn bè, phúc lợi, xếp hạng, chat...)
# ui đọc thẳng Frame.
# cells của bag, level_up, enhance, signet là {"slots": ô -> món đã ghép tên và ảnh, "capacity", "used"}.
# - item: card.main.skill là true thì ảnh lấy ở Assets.effects.icons, còn lại ở Assets.icons.
# - shop: state.open là false thì chỉ đổi số mua được, bảng giữ món đang chọn; bảng đang đóng thì vẫn đóng.
# - auto_panel: bảng đang mở thì chỉ nhận choices, giữ phần người chơi đang sửa.
# - hotkeys.changed: -2 là mở bảng hoặc không ô nào vừa đổi, -1 là vừa xóa hết phím, từ 0 là ô vừa gán.
# - prayer_spin: tin đầu của một vòng quay là lúc khóa nút.
# - preview_pose: trả lời một Intent cùng tên. Hai bảng xem cùng một nhân vật thì hỏi lần lượt.
# - map_image.token là state.id của local_map; world_map.token là token của thao tác open_world.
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
