# Chế độ khán giả (#237): client nhận đúng khung của bot và chỉ vẽ. Người xem xin điều khiển thì chơi trên chính phiên
# của bot, không nạp lại nhân vật, map hay giao diện (KiemTheMobile#295).

# Ai đang giữ nhân vật.
enum Grip {
	NONE,        # kênh xem không có điều khiển, hoặc chưa biết: không hiện nút
	BOT,         # bot đang chơi, xin điều khiển được
	ASKING,      # đã bấm Điều khiển, chờ bot dừng tay; hủy được
	MINE,        # người xem này đang điều khiển
	OTHER,       # người khác đang xin hoặc đang điều khiển
	RETURNING,   # đang trả lại cho bot
}

# true từ lúc mở trang tới lúc đóng, kể cả khi đang điều khiển.
var active := false
# Chỉ MINE mới có thao tác gửi lên server. Mọi giá trị khác thì game, ui và infra chặn như lúc chỉ xem.
var grip := Grip.NONE
var note := ""                  # câu báo gần nhất về điều khiển, infra tự xóa khi hiện đủ lâu
var name := ""                  # tên bot đang xem
var ended := ""                 # lý do kết thúc, rỗng khi còn xem
var detail := ""
var rejoining := false          # bot đang vào lại game
var loading := {}               # frames, bytes: tiến độ nạp ảnh chụp trước khi dựng cảnh
var attributes := {}            # bảng chỉ số mới nhất server gửi cho bot
