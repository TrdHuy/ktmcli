# Nội dung mới của một bảng. PANELS ghi khóa bắt buộc của data, cùng bảng với View của game (test src/tests so hai
# bảng). Ảnh, tên phái, chân dung... ui lấy từ Assets đã nhận ở Screen.open(), không đi kèm data.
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

# Bảng chọn phái (KiemTheMobile#517). Các khóa dưới đây luôn có trong phần cùng tên.
# - state.mode: một tên trong DOJO_MODES. first không đóng được. busy: đang chờ server, khóa nút. refusal: lý do server từ chối, rỗng khi không có.
#   faction, route, skill: phần đang xem, skill là mã chiêu.
# - faction: element 1-5 theo ngũ hành. locked: lý do không chọn được (sai giới tính), rỗng là chọn được.
# - skill: chiêu thử của nhánh, theo thứ tự ô. attack: đòn đánh, false là chiêu hỗ trợ.
# - dojo_show: nhân vật biểu diễn chiêu đang xem, cùng dạng preview_pose, kèm effect là dãy khung hiệu ứng. Đổi chiêu thì gửi lại từ đầu.
# - dojo_joined: vừa bái sư xong, ui chạy nghi lễ một lần. items: món vừa nhận, cùng dạng reward.item.
const DOJO_MODES := ["first","change","join"]
const DOJO := {
	"state": ["mode","factions","faction","route","skill","busy","refusal"],
	"faction": ["id","name","element","locked","routes"],
	"route": ["id","name","skills"],
	"skill": ["id","name","text","icon","attack"],
}

# Kỹ Năng Sống (KiemTheMobile#492). Các khóa dưới đây luôn có trong phần cùng tên; khóa cũ của ba bảng crafting vẫn còn tới khi bảng mới thay xong.
# - choices: cả nghề đang mở. gene: 1 là Gia công (tốn tinh lực), 0 là Chế tạo (tốn hoạt lực). trades: [{"id", "name", "level"}], level -1 là chưa có nghề.
#   trade: nghề đang mở. kinds: mã loại -> tên. rows: mọi công thức của nghề, kể cả chưa đủ cấp. chosen: mã công thức đang chọn, -1 là chưa có.
#   back: tên món của công thức sẽ quay lại sau khi sang công thức của một nguyên liệu, rỗng thì không có nút quay lại.
# - row: series: 1-5 theo ngũ hành, 0 là không có hệ. locked: nghề chưa đủ cấp.
#   ui tự tìm và lọc trên rows, không hỏi lại game.
# - part: một nguyên liệu. owned: số đang có, need: số cho một lần. where: câu chỉ chỗ lấy. recipe: công thức làm ra nó, -1 là không có.
# - status: most là số lần làm được lúc này theo nguyên liệu và điểm, 0 khi túi đầy. made, total: đợt đang chạy, total 0 là không có đợt.
#   stopping: người chơi đã bấm Dừng, lần đang chế vẫn chạy nốt. warnings: mọi thứ đang thiếu, mỗi dòng một câu. refill: câu chỉ cách hồi điểm.
#   exp, goal: kinh nghiệm nghề và mốc lên cấp; goal 0 là đã cao nhất.
# - crafting_enough: mã các công thức đủ nguyên liệu, đủ điểm và đủ cấp. Gửi lại khi túi, điểm hoặc cấp nghề đổi.
# - crafting_result: món thật sự vừa vào túi sau một lần chế, và đó là lần thứ mấy của đợt. Không nhận ra món thì items rỗng, ui không đoán theo tỷ lệ.
const CRAFTING := {
	"choices": ["gene","trades","trade","kinds","rows","chosen","back"],
	"row": ["id","name","kind","level","series","icon","color","locked"],
	"part": ["owned","need","where","recipe"],
	"status": ["most","made","total","stopping","warnings","refill","exp","goal"],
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
