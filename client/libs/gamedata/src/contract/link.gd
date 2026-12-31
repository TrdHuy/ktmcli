# Đường nối và các màn trước khi vào game.
var role := 0
var name := ""
var spawn := Vector2.ZERO
# Tài khoản máy này đã nhớ, mới dùng nhất đứng đầu (KiemTheMobile#433). Chỉ có ở phase guest, authenticating, lost.
# Mỗi dòng: user; ready là máy có giữ mật khẩu nên đăng nhập được ngay; server, name, level, faction, sex của lần chơi gần nhất,
# thiếu khi chưa vào game lần nào. Không bao giờ có mật khẩu ở đây.
var saved := []
var login_wait := ""            # bước đang chờ khi phase là authenticating
var enabled := true
var failure := ""
var failure_title := ""
var role_error := ""
var role_title := ""
var servers := []               # nhóm server, chỉ có ở phase servers
var recent = null               # server chọn lần trước
var choices := []               # nhân vật, chỉ có ở phase roster
var villages := []              # mã làng tân thủ, chỉ có ở phase creation
var loading := {}               # tiến độ vào map: name, actors, percent, stage, message, retry_title, region, spawn
var now := 0                    # giờ server, ms; 0 khi chưa vào game
var ping := -1
var responses := -1
var rate := 0.0                 # khung hình mỗi giây đo được
var charge := -1                # pin, phần trăm
var gm_auth := 0
var gm_help := []
var editor_ready := false
var trace_visual := false
