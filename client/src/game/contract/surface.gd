# Những gì game cần biết về màn hình ở khung này, src/client_app.gd chép từ ui.
var view := Vector2.ZERO        # cỡ màn hình
var margin := 0.0               # lề tai thỏ
var panels := {}                # tên bảng đang mở (khóa của View.PANELS) -> true
var skills_shown := false       # thanh kỹ năng đang hiện
var reserve_gear := false       # đang xem bộ đồ dự phòng
var book_quest := 0             # nhiệm vụ đang chọn trong sổ, 0 khi không có
var touched := false            # có ngón chạm màn hình kể từ khung trước, kể cả trên bảng
# id người chơi -> chiều cao nhãn trên đầu theo điểm màn hình, tính từ role_rows[i].point trở lên, không gồm bong bóng chat. Là số của khung
# trước: đổi theo số dòng của nhãn chứ không theo chỗ đứng nên trễ một khung không làm hình rung. Thiếu id thì coi như không có nhãn.
var label_heights := {}
var calm := false               # người chơi chọn giảm chuyển động: không rung khung hình, không quầng đỏ, không đốm sáng bay
var trial := {}                 # bài đo hiệu năng của infra
