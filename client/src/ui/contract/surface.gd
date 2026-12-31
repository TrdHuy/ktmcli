# Trạng thái màn hình ở khung này.
var view := Vector2.ZERO
var panels := {}                # tên bảng đang mở (khóa của PanelView.PANELS) -> true
var skills_shown := false
var reserve_gear := false       # đang xem bộ đồ dự phòng
var book_quest := 0             # nhiệm vụ đang chọn trong sổ
var touched := false            # có ngón chạm màn hình kể từ lần gọi trước, kể cả trên bảng
# Nhãn trên đầu người chơi, kể cả mình: id -> từ chỗ đặt nhãn (Scene.role_rows[i].point) lên mép trên của dòng cao nhất, tính bằng điểm
# màn hình. Không tính bong bóng chat. Người chưa có nhãn thì không có trong bảng. Lấy theo lần Screen.draw() gần nhất.
var label_heights := {}
var click_ready := true         # false khi một bảng, hộp thoại hoặc màn che chặn cảnh
var calm := false               # người chơi chọn giảm chuyển động
