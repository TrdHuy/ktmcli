# Ảnh chụp một khung hình của phiên. infra ghi, src/client_app.gd chuyển nguyên đối tượng cho flow, game và ui.
#
# Quy ước cho mọi kiểu trong thư viện này:
# - Tên trường giữ đúng khóa của bảng session() hiện nay, để đợt 3 đối chiếu được từng trường.
# - Bên đọc không sửa, và không giữ Frame hay phần con của nó sang khung hình sau. infra được dùng lại đối tượng.
# - Trường kiểu Dictionary hoặc Array trỏ thẳng tới bảng sống của driver, không chép. Bảng quái, người chơi và túi đồ
#   có thể vài trăm dòng, chép mỗi khung hình là tốn. Dòng bên trong giữ khóa số của giao thức.
# - Trường không khai kiểu là trường có thể null; null nghĩa là "server chưa gửi" hoặc "không có tin mới".
const Link = preload("link.gd")
const Hero = preload("hero.gd")
const World = preload("world.gd")
const Events = preload("events.gd")
const Replies = preload("replies.gd")
const Watch = preload("watch.gd")
const Update = preload("update.gd")

const PHASES := ["guest","authenticating","servers","roster","loading_villages","creation","creating","entering",
	"loading_region","playing","disconnected","reconnecting","lost","role_error","resource_error"]

var phase := "guest"
var update := Update.new()      # tải nội dung lúc khởi động; trước khi vào màn đăng nhập chỉ có phần này
var link := Link.new()          # đăng nhập, chọn server, chọn nhân vật, lỗi, ping
var hero := Hero.new()          # nhân vật của người chơi (hoặc của bot khi xem)
var world := World.new()        # người, quái, NPC, đồ rơi quanh nhân vật
var events := Events.new()      # tin một lần, đã lấy khỏi hàng đợi của driver
var replies := Replies.new()    # nội dung bảng server vừa trả
var watch := Watch.new()        # chế độ khán giả (#237)
