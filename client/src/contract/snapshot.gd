# Ảnh chụp trạng thái của client. Bài kiểm chạm vào màn hình như người chơi rồi đọc ở đây.
var phase := ""
var content := ""               # phase tải nội dung lúc khởi động
var spectating := false         # mở bằng kênh xem bot, kể cả lúc đang điều khiển
var driving := false            # đang điều khiển bot
var screens := []               # các màn đang hiện, cùng tên với trang web chứa game đọc
var panels := []                # bảng đang mở
var online := false
var map_id := 0
var hero := Vector2.ZERO
# Nhân vật và cần điều khiển
var facing := 0
var action := ""
var armed := false
var striking := false
var intent := Vector2.ZERO
var owner := -1
