# Điều kiện lúc mở game.
var platform := ""              # OS.get_name(): Android, iOS, Web, Windows, Linux
var origin := ""                # nguồn nội dung, rỗng khi cấu hình sai
var reachability := "unknown"   # none, carrier, local, unknown
var remembers := false          # máy nhớ được tài khoản; có giữ cả mật khẩu không thì xem ready ở Link.saved
var trace_portals := false
# Bản QA có bật đo hiệu năng: ui ghi nhật ký đóng mở bảng cho scripts/tablet_smoke.py.
var trace_panels := false
# Hai cài đặt chỉ nhớ trên máy này, ghi bằng Device.save_feel(). Chưa có file hoặc file hỏng thì giữ mặc định.
var vibration := true
var calm := false               # giảm chuyển động
# Chế độ khán giả: trang chứa game đặt. route rỗng là chơi bình thường.
var watch_route := ""
var watch_ticket := ""
