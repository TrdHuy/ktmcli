# Chuỗi tân thủ "Thiên Võ Đường" (KiemTheMobile#517). Server giữ toàn bộ kịch bản và tiến độ; client chỉ vẽ theo bảng này,
# không biết trước chặng nào làm gì.
#
# Gói 50155, server gửi (protobuf, đúng thứ tự trường dưới đây). Gửi khi vào game và mỗi khi có gì đổi. Mỗi gói là trạng thái đầy
# đủ, trừ kits và places: rỗng nghĩa là giữ danh sách đã nhận.
# Nhân vật không ở trong chuỗi thì server không gửi gói nào.
#
# Gói 50155, client gửi (chữ ASCII): "action:faction:route", action là một giá trị trong ACTIONS. Trả lời luôn là một gói trạng thái;
# bị từ chối thì refusal có chữ và trạng thái giữ nguyên.
const COMMAND := 50155
const LAYOUT := "int int int text text int int int int int int text text int text *dojo_kit *dojo_place"
const KIT_LAYOUT := "int int *int"
const PLACE_LAYOUT := "int text"
const FIELDS := ["stage","faction","route","title","goal","done","total","map","x","y","next","speaker","line","fade","refusal","kits","places"]
# refresh: hỏi lại trạng thái, faction và route là 0. go: sang nơi của chặng, cũng dùng khi vào lại sau lúc rớt mạng; faction và route là 0.
const ACTIONS := {"refresh":0,"choose":1,"go":2,"join":3}
enum Next {NONE, CHOOSE, GO, JOIN}

var stage := 0                  # 1 tới 10; 0 là đã bái sư xong, lúc đó chỉ fade còn nghĩa
# Phái và nhánh đang thử, 0 là chưa chọn. Hero.faction và Hero.route cũng mang hai số này để chiêu, dáng và vũ khí chạy như thường,
# nên đã thật sự vào phái là khi Hero.faction khác 0 và (Hero.dojo là null hoặc stage là 0).
var faction := 0
var route := 0
var title := ""
var goal := ""                  # câu mục tiêu trên bảng nhiệm vụ
var done := 0
var total := 0                  # 0 là chặng không đếm
var map := 0                    # nơi cần tới; 0 là không có chỗ để chỉ
var x := 0
var y := 0
var next := Next.NONE           # việc chờ người chơi bấm: mở bảng chọn phái, lên đường, hoặc bái sư
var speaker := ""
var line := ""                  # câu thoại mới, hiện ở cạnh màn hình, không chặn tay; rỗng thì giữ câu cũ tới khi hết giờ
var fade := 0                   # sức của chiêu thử sau bái sư, phần trăm; 0 là đã hết
var refusal := ""               # lý do từ chối yêu cầu vừa gửi
var kits := []                  # [phái, nhánh, [mã chiêu]] theo đúng thứ tự ô trên vòng kỹ năng
# [mã bản đồ, tên hiện ra] của các nơi chuỗi này đi qua, theo thứ tự tới. Khi stage khác 0, tên này thay tên bản đồ ở mọi chỗ người chơi
# thấy, kể cả màn chờ. Client tải trước gói của các bản đồ này trong nền; tải trước hỏng thì thôi, tới nơi sẽ tải như thường.
var places := []
