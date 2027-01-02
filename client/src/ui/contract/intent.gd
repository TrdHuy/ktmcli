# Một thao tác của người chơi. OPS ghi trường luôn có trong data; trường tùy hành động giữ như hiện nay.
# Mỗi op có đúng một nơi nhận: flow, game hoặc infra (test src/tests kiểm).
const OPS := {
	# Khởi động, đăng nhập, chọn nhân vật
	"answer_network": ["accepted"], "answer_update": ["accepted"], "answer_app_update": ["accepted"], "retry": [],
	"login": ["user","password","remember"], "access": ["action","fields"], "server": ["id"], "back_login": [],
	"login_saved": ["user"], "forget_account": ["user"],
	"new_role": [], "select": ["index"], "create": ["nickname","sex","village"], "role_back": [], "role_exit": [],
	"reconnect": [], "leave": [], "exit_game": [], "confirm_quit": [], "settings_quit": [],
	"retry_scene_pack": ["serial"],
	# Di chuyển, bản đồ
	"open_map": [], "open_world": ["token"], "navigate_here": ["map","position"], "world_travel": ["destination"],
	"chat_route": ["map","position"], "share_location": ["draft","limit"], "lock_move": [], "jump": [], "sit": [],
	"mount": [], "toggle_trial": [],
	# Chiến đấu, mục tiêu, tự đánh
	"select_peer": ["role","enemy"], "fight": ["role"], "duel": ["role"], "pk_mode": ["mode"], "revive": ["method"],
	"auto_panel": [], "save_auto": ["values"], "hotkey": ["index","id"], "tree": ["action"], "quick_item": ["slot"],
	# hotkey.index: -1 xóa hết, 0–7 là ô kỹ năng, 8 là Vòng sáng (cùng số với Hit.slot). auto_fight.mode: "train", "pk", hoặc "" để tắt.
	# aim.directional: true thì đánh theo hướng, không tự chọn mục tiêu (KiemTheMobile#509).
	"auto_fight": ["mode"], "aim": ["directional"],
	# NPC, gian hàng, mua bán
	"talk_npc": ["npc"], "visit_stall": ["id"], "answer": [], "stall": ["action"], "shop": ["action"], "trade": ["action"],
	# Túi đồ, cường hóa, chế tạo
	"open_bag": [], "inspect_item": ["row"], "use_items": ["ids","item"], "bag_modify": ["action","item"], "sort_bag": [],
	"swap_set": [], "warehouse": ["action"], "submission": ["action","submit_revision"],
	# Sự kiện của ba bảng cường hóa: kind, submit, close và các thao tác lên món
	"level_up_item": ["action"], "enhance_item": ["action"], "signet_item": ["action"],
	"crystals": ["action"],
	# Kỹ Năng Sống, action: open, close, tab (id: 1 Gia công, 0 Chế tạo), category (id nghề), select (id công thức), stop, back.
	# make (times): chế từng này lần, 0 là tới khi hết nguyên liệu. game chờ server trả lời từng lần rồi mới gửi lần sau.
	# follow (id nguyên liệu): sang công thức làm ra nguyên liệu đó. once, all, kind, level của bảng cũ bỏ khi bảng mới thay xong (KiemTheMobile#492).
	"production": ["action"],
	# Nhân vật, nhiệm vụ
	"profile": [], "preview_pose": ["model","skin","male","glow"], "portrait": ["id"], "attributes": ["points"], "title": ["id"],
	"book": ["kind"], "quest_detail": ["id"], "abandon": ["id","db"], "agenda": ["day"],
	# Người chơi khác, chat
	"people": ["action"], "team": ["action","other"], "guild": ["action"], "family": ["action"], "mail": ["action"],
	"friends": ["action"], "chat": ["channel","to","content"],
	"voice_begin": [], "voice_stop": [], "voice_preview": [], "voice_release": [], "voice_send": ["to","channel"],
	"voice_download": ["id"],
	# Hoạt động
	"welfare": ["action","kind"], "bonus_claim": [], "bonus_map": ["id","token"], "shells": ["action","bet"],
	"draw": ["action","method"], "prayer": ["action"], "rounds": ["action"], "standings": ["event"],
	"specials": [], "territories": [],
	# Câu hỏi của server, quản trị
	"message_reply": ["id","kind","accepted","value"], "second_password": ["value"], "challenge": ["answer"],
	"submit_editor": ["text","role"],
	# Điều khiển bot đang xem; control_return còn dùng để hủy lúc đang chờ
	"control_take": [], "control_return": [],
	# Thiết lập
	"settings": [], "save_settings": ["values"], "outfit": [],
	# Hướng dẫn người chơi mới. id là Cue.id; guide_skip chỉ phát sau khi người chơi xác nhận, trừ khi Cue.called
	"guide_next": ["id"], "guide_skip": [], "guide_restart": [],
	"guide_start": ["name"],                    # nút hướng dẫn trong một bảng; name là tên bảng, như "crafting"
	# Chuỗi tân thủ (KiemTheMobile#517), action:
	# open: mở bảng chọn phái. look (faction, route, skill): đổi phần đang xem trong bảng, không gửi server.
	# choose, join (faction, route): thử phái này, hoặc bái sư; join chỉ phát sau hộp xác nhận. go: lên đường. close: đóng bảng.
	"dojo": ["action"],
	# Chỉ nhớ trên máy, không gửi server
	"save_feel": ["vibration","calm"],
}

var op := ""
var data := {}
