# Trạng thái màn hình ở khung này.
var view := Vector2.ZERO
var panels := {}                # tên bảng đang mở (khóa của PanelView.PANELS) -> true
var skills_shown := false
var reserve_gear := false       # đang xem bộ đồ dự phòng
var book_quest := 0             # nhiệm vụ đang chọn trong sổ
var click_ready := true         # false khi một bảng, hộp thoại hoặc màn che chặn cảnh
var calm := false               # người chơi chọn giảm chuyển động
