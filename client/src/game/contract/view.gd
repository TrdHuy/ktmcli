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
# - hotkeys.changed: -2 là mở bảng hoặc không ô nào vừa đổi, -1 là vừa xóa hết phím, từ 0 là ô vừa gán. bindings.slots: 0–7 kỹ năng, 8 Vòng sáng.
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
	"crafting_status": ["status"], "crafting_enough": ["recipes"], "crafting_result": ["items","turn"],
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
	# Chuỗi tân thủ
	"dojo": ["state"], "dojo_show": ["skill","model","poses","glow","effect"], "dojo_joined": ["faction","route","items"],
}

# Hình dạng của bảng dojo ghi ở ui/contract/panel_view.gd.
const DOJO_MODES := ["first","change","join"]
const DOJO := {
	"state": ["mode","factions","faction","route","skill","busy","refusal"],
	"faction": ["id","name","element","locked","routes"],
	"route": ["id","name","skills"],
	"skill": ["id","name","text","icon","attack"],
}

# Khung chi tiết: bảng "item" mang card = {"main": thẻ, "other": thẻ của món đang mặc hoặc {}, "actions": nút}. Thẻ có đủ khóa của CARD.
# - title: tên không kèm mức cường hóa. forge: mức cường hóa, 0 thì không hiện "+N". name giữ như cũ, có cả mức cường hóa.
# - tags: chữ của hàng nhãn. Trang bị thì nhãn đầu là loại trang bị (is_type true): [{"text", "is_type"}].
# - sections: các mục theo đúng thứ tự hiện: [{"kind", "title", "value", "rows"}]. kind là một tên trong SECTIONS. title rỗng thì mục không
#   có tiêu đề. value là chữ nằm cùng hàng với tiêu đề, rỗng nếu không có.
# - rows: [{"text", "value", "tint", "change"}]. value rỗng thì text là câu chạy hết bề ngang, ngược lại text là tên và value nằm bên phải.
#   text và value có thể mang thẻ <color=...>; chữ ngoài thẻ theo màu tint (RRGGBB, tính cho nền tối).
# - change chỉ khác 0 ở mục "compare": 1 là hơn món đang mặc, -1 là kém. Mục này chỉ có ở main, khi có other và chỉ số hai món khác nhau.
#   Hơn hay kém do bên dựng thẻ quyết định, ui không đọc số trong chữ.
# - coin: đơn vị tiền của price: 0 Bạc khóa, 1 Bạc, 2 Đồng, 3 Đồng khóa, -1 là thứ khác hoặc không có giá.
# Khung kỹ năng dùng cùng hình dạng này. lines (dãy dòng phẳng) còn trong thẻ, ui chỉ vẽ nó khi thẻ không có sections.
# ui không dò chữ để biết mục. Gặp kind lạ thì vẫn hiện mục đó, không có biểu tượng.
const CARD := ["name","title","forge","color","quality","units","icon","tags","sections","author","price","coin"]
const SECTIONS := ["wealth","require","suited","basic","attributes","compare","hidden","set","enhance","mount","book","skill","formation",
	"signet","refine","expiry","intro"]

var panel := ""
var data := {}
