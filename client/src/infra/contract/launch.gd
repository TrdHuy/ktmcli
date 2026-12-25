# Điều kiện lúc mở game.
var platform := ""              # OS.get_name(): Android, iOS, Web, Windows, Linux
var origin := ""                # nguồn nội dung, rỗng khi cấu hình sai
var query := ""                 # phần ?... của trang, chỉ có trên web
var reachability := "unknown"   # none, carrier, local, unknown
var remembers := false          # máy lưu được tài khoản
var trace_portals := false
# Chế độ khán giả: trang chứa game đặt. route rỗng là chơi bình thường.
var watch_route := ""
var watch_ticket := ""
