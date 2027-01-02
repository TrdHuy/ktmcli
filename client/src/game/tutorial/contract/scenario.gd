# Kịch bản hướng dẫn trong gói nội dung (tutorial.json) và các loại điều kiện client hiểu (KiemTheMobile#437).
#
# Client chỉ biết loại, không biết nhiệm vụ, NPC hay nút nào cụ thể. Gặp loại lạ hoặc thiếu trường thì bỏ đúng bước đó
# và báo một lần trong log; SCHEMA khác thì bỏ cả file và game chạy như không có hướng dẫn.
#
# {"schema": SCHEMA, "speakers": {mã: {"name", "portrait"}}, "guides": [GUIDE]}
# Mỗi khung hình chọn đúng một bước: guide trước thắng guide sau, trong một guide thì bước trước thắng bước sau. Bước đang
# hiện được giữ tới khi xong hoặc khi "when" của nó không còn đúng, kể cả lúc một bước khác vừa đủ điều kiện.
const SCHEMA := "kiemthe.tutorial.v1"

# id: không trùng, không đổi sau khi phát hành vì tiến độ lưu theo tên này.
# stop: đủ MỘT điều kiện là cả guide không hiện nữa (đã vào phái thì hết phần tân thủ). [] là không bao giờ.
# newcomer: true là phần dành cho người mới. Nhân vật chưa có tiến độ trên máy mà đã đủ stop của mọi guide newcomer là nhân
# vật cũ: coi như đã bỏ qua, không hiện gì tới khi người chơi bật lại.
const GUIDE := ["id","newcomer","stop","steps"]

# when: đủ TẤT CẢ thì bước được hiện. done: đủ MỘT điều kiện khi bước đang hiện thì xong một lần.
# times: xong bao nhiêu lần thì thôi; 0 là luôn hiện lại khi đủ when (dùng cho lời nhắc lúc đứng yên).
# speaker, targets, gesture, dim: xem Cue. speaker rỗng là không có người dẫn.
const STEP := ["id","when","done","times","speaker","text","targets","gesture","dim"]

# Điều kiện là một Dictionary có "is" là tên loại, kèm các trường dưới đây. Thêm "not": true để đảo.
const CONDITIONS := {
	# Nhiệm vụ chính, theo mã
	"quest": ["id","state"],                    # state: một trong QUEST_STATES
	"quest_type": ["type"],                     # TargetType của nhiệm vụ chính đang làm mà chưa đủ
	"quest_ready": [],                          # nhiệm vụ chính đang làm đã đủ để trả
	"quest_any": [],                            # có nhiệm vụ chính, kể cả mới chờ nhận
	# Nhân vật
	"level": ["min"],
	"joined": [],                               # đã bái sư; phái đang thử không tính
	"dojo": ["stage"],                          # đang ở chặng tân thủ này; 0 là không ở trong chuỗi (KiemTheMobile#517)
	"points": [],                               # còn điểm tiềm năng chưa cộng
	"skill_points": [],                         # còn điểm kỹ năng chưa cộng
	"wearable": [],                             # trong túi có món mặc được mà ô đó đang trống
	"item": ["id"],                             # có món này trong túi
	"mount": [],                                # đang đeo thú cưỡi
	"riding": [],
	"map": ["id"],                              # đang ở bản đồ này
	# Việc đang diễn ra
	"moved": ["cells"],                         # đã tự đi (không phải tự tìm đường) từng này ô kể từ lúc bước hiện
	"pathing": [],                              # đang tự tìm đường
	"fighting": [],
	"auto": [],                                 # đang tự đánh
	"panel": ["name"],                          # bảng đang mở, tên trong View.PANELS
	"idle": ["seconds"],                        # không chạm màn hình và không đi, đánh trong từng này giây
	"read": [],                                 # chỉ dùng trong done: người chơi bấm "Tiếp"
	# Bảng Kỹ Năng Sống (KiemTheMobile#465)
	"product": ["id"],                          # món đang chọn để chế
	"crafted": [],                              # đã chế xong một món kể từ lúc bước hiện
	"craft_gene": ["gene"],                     # đang ở Gia công (1) hoặc Chế tạo (0) (KiemTheMobile#492)
	"craft_trade": ["id"],                      # đang mở nghề này
	"crafting": [],                             # server đã nhận, món đang được chế
	# Chỉ dùng trong when: người chơi vừa bấm nút hướng dẫn tên này, xem start() ở tutorial.gd. Bước có điều kiện này chỉ hiện
	# trong lượt đó, kể cả khi đã bỏ qua hướng dẫn. Lượt đi theo thứ tự: xong một bước thì không quay lại bước đó và các bước
	# trước nó, "times" không tính. Xong bước cuối, hoặc 10 giây không bước nào hợp, thì hết lượt.
	# Không lưu tiến độ, bấm lại thì xem từ đầu.
	"started": ["name"],
}
# offered: bảng nhiệm vụ ghi "Tiếp theo", phải tới NPC để nhận. taken: đang làm. ready: đủ để trả. done: đã trả.
const QUEST_STATES := ["offered","taken","ready","done"]
