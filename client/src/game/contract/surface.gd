# Những gì game cần biết về màn hình ở khung này, src/client_app.gd chép từ ui.
var view := Vector2.ZERO        # cỡ màn hình
var margin := 0.0               # lề tai thỏ
var panels := {}                # tên bảng đang mở (khóa của View.PANELS) -> true
var skills_shown := false       # thanh kỹ năng đang hiện
var reserve_gear := false       # đang xem bộ đồ dự phòng
var book_quest := 0             # nhiệm vụ đang chọn trong sổ, 0 khi không có
var touched := false            # có ngón chạm màn hình kể từ khung trước, kể cả trên bảng
var trial := {}                 # bài đo hiệu năng của infra
