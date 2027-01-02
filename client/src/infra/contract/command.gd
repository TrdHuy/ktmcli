# Một lệnh gửi server. data giữ Dictionary vì mỗi op có bộ trường riêng và giá trị đi thẳng vào gói tin;
# hai bảng dưới ghi trường bắt buộc của từng op. Trường khác tùy hành động, giữ đúng như session.perform() hiện nay.
#
# "motion" có hai dạng: đi (origin, target, path, direction) hoặc dừng (stop, direction).
# "submission" mã 252 cần thêm code; "stall" action 7 cần thêm id.

# Trước khi vào game, và lúc rời game. Gọi bằng Connection.enter().
const ENTRY := {
	"login": ["user","password","remember"], "server": ["id"], "back_login": [],
	"new_role": [], "select": ["index"], "create": ["nickname","sex","village"],
	"role_back": [], "role_exit": [], "reconnect": [], "leave": [],
	# Tài khoản đã nhớ, theo Link.saved (KiemTheMobile#433). infra tự lấy mật khẩu trong kho khóa của máy; không giữ mật khẩu
	# (ready false) hoặc mở không được thì báo lỗi ở Link.failure như đăng nhập sai. forget_account xóa cả mật khẩu.
	"login_saved": ["user"], "forget_account": ["user"],
}

# Trong game. Gọi bằng Connection.send().
const PLAY := {
	# Di chuyển
	"motion": ["direction"], "location": ["point"], "travel": ["goal","item","use_npc"],
	"portal": ["map","key","x","y"], "mount": [],
	# Chiến đấu
	"cast": ["skill","direction","target","point"], "sit": ["point","direction"], "toggle_aura": [],
	"fight": ["role","confirmed"], "duel": ["role"], "pk_mode": ["mode"], "revive": ["method"],
	# Vật phẩm
	"use_items": ["ids"], "bag_modify": ["action","item"], "sell": ["label"], "sort_bag": [], "swap_set": [],
	"warehouse": ["action"], "take": ["take","goods"], "collect": ["collect"], "forge": ["command"],
	"submission": ["command"], "craft": ["id","profession"],
	# Mua bán
	"shop": ["action"], "stall": ["action"], "trade": ["action"],
	# Nhân vật
	"profile": [], "portrait": ["id"], "attributes": ["points"], "title": ["id"], "distribute": ["route","changes"],
	"hotkey": [], "save_auto": ["values"], "save_settings": ["text"],
	# Nhiệm vụ, NPC, câu hỏi của server
	"talk": ["npc"], "answer": [], "abandon": ["db","id"], "message_reply": ["id","kind","accepted","value"],
	"second_password": ["value"], "challenge": ["answer"], "submit_editor": ["text","role"],
	# Người chơi khác
	"people": ["action"], "team": ["action","other"], "guild": ["action"], "family": ["action"], "mail": ["action"],
	"friends": ["action"], "chat": ["channel","to","content"],
	# Hoạt động
	"welfare": ["action","kind"], "bonus_claim": [], "shells": ["action"], "draw": ["action"], "prayer": ["action"],
	"rounds": ["action"], "standings": ["event"], "specials": [], "territories": [],
	# Chuỗi tân thủ: action là tên trong Dojo.ACTIONS (KiemTheMobile#517)
	"dojo": ["action","faction","route"],
	# Hướng dẫn người chơi mới. Không gửi server: ghi vào máy theo server và nhân vật; Hero.guide_progress đổi theo
	"save_guide": ["skipped","seen"],
}

# Điều khiển bot đang xem (KiemTheMobile#295). Gọi bằng Connection.send(); kết quả đọc ở Frame.watch.
# control_return còn dùng để hủy lúc đang chờ bot dừng tay.
const WATCH := {"control_take": [], "control_return": []}

# Tin nhắn thoại. Gọi bằng Sound.voice().
const VOICE := {
	"voice_begin": [], "voice_stop": [], "voice_preview": [], "voice_release": [],
	"voice_send": ["to","channel"], "voice_download": ["id"],
}

var op := ""
var data := {}
