# Chạm đối tượng trên bản đồ

Mốc Unity `67914e664ec805c9083f71f6ee1431f7478e4325`. `ClickableCollider2D.cs` kiểm tra giao diện lúc nhấn và nhả. Unity chỉ gửi `OnMouseUpAsButton` khi nhả đúng đối tượng đã nhấn. Godot ghi nhận từng ngón tay ở bước nhận input chưa được giao diện xử lý, kiểm tra lại đối tượng khi nhả và bỏ lần nhấn bị hủy.

| Đối tượng | Trước | Sau |
|---|---|---|
| Người chơi khác | Chọn từ danh sách gần đây | Có thể chạm nhân vật trên bản đồ. Khi nhả đúng mục tiêu, bỏ chọn quái, chọn nhân vật và cập nhật chân dung theo `Character_Event.cs:29–37` và `GScene_Actions.cs:273` |
| Người chơi mở quầy | Bắt đầu đi đến quầy hoặc mở quầy ngay khi nhấn | Thực hiện sau khi nhả đúng nhân vật. Kéo ra ngoài hoặc nhả trên giao diện không mở quầy |
| Quái và vật phẩm rơi | Kiểm tra riêng đối tượng lúc nhấn và nhả | Dùng chung quy tắc nhận và hủy thao tác. Vẫn kiểm tra thế hệ bản đồ của quái và đối tượng vật phẩm khi ID được dùng lại |

`OtherRole.prefab` đặt Model tại (-160, -120), tâm BoxCollider2D tại (150, 170), kích thước 100 × 150. Sau khi đảo trục Y, vùng chạm bắt đầu tại (-60, -125) tính từ chân nhân vật. Khi nhiều người chồng lên nhau, ưu tiên người phía trước theo tọa độ Y hiển thị. Chưa đối chiếu thứ tự chọn khi nhiều loại đối tượng cùng chồng lên một điểm.

Chạy `godot --headless --path client --script "$PWD/scripts/test_world_click.gd"` trên Linux. Bài thử dùng cảnh game cục bộ, thay thao tác gửi yêu cầu quầy bằng ghi nhận trong bộ nhớ. Đã kiểm tra vùng chạm sau biến đổi tọa độ, nhấn nhiều ngón, kéo, vị trí thay đổi, đổi đối tượng cùng ID, vùng điều khiển, hủy, mất focus và chuyển bản đồ. Cần kiểm tra riêng NPC, điểm thu thập, vùng động và thao tác trên thiết bị. Chưa thấy prefab hay scene ghim nào gắn `FitCollider2D`.
