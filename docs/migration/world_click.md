# Chạm đối tượng trên bản đồ

Mốc Unity `67914e664ec805c9083f71f6ee1431f7478e4325`. `ClickableCollider2D.cs` kiểm tra giao diện lúc nhấn và nhả. Unity chỉ gửi `OnMouseUpAsButton` khi nhả đúng đối tượng đã nhấn. Godot ghi nhận từng ngón tay ở bước nhận input chưa được giao diện xử lý, kiểm tra lại đối tượng khi nhả và bỏ lần nhấn bị hủy.

| Đối tượng | Trước | Sau |
|---|---|---|
| Người chơi khác | Chọn từ danh sách gần đây | Có thể chạm nhân vật trên bản đồ. Khi nhả đúng mục tiêu, bỏ chọn quái, chọn nhân vật và cập nhật chân dung theo `Character_Event.cs:29–37` và `GScene_Actions.cs:273` |
| Người chơi mở quầy | Bắt đầu đi đến quầy hoặc mở quầy ngay khi nhấn | Thực hiện sau khi nhả đúng nhân vật. Kéo ra ngoài hoặc nhả trên giao diện không mở quầy |
| Quái và vật phẩm rơi | Kiểm tra riêng đối tượng lúc nhấn và nhả | Dùng chung quy tắc nhận và hủy thao tác. Vẫn kiểm tra thế hệ bản đồ của quái và đối tượng vật phẩm khi ID được dùng lại |

`OtherRole.prefab` đặt Model tại (-160, -120), tâm BoxCollider2D tại (150, 170), kích thước 100 × 150. Sau khi đảo trục Y, vùng chạm bắt đầu tại (-60, -125) tính từ chân nhân vật. Khi nhiều người chồng lên nhau, ưu tiên người phía trước theo tọa độ Y hiển thị. Chưa đối chiếu thứ tự chọn khi nhiều loại đối tượng cùng chồng lên một điểm.

Chạy `godot --headless --path client --script "$PWD/scripts/test_world_click.gd"` trên Linux. Bài thử dùng cảnh game cục bộ, thay thao tác gửi yêu cầu quầy bằng ghi nhận trong bộ nhớ. Đã kiểm tra vùng chạm sau biến đổi tọa độ, nhấn nhiều ngón, kéo, vị trí thay đổi, đổi đối tượng cùng ID, vùng điều khiển, hủy, mất focus và chuyển bản đồ. Cần kiểm tra thao tác trên thiết bị. Chưa thấy prefab hay scene ghim nào gắn `FitCollider2D`.

## NPC, điểm thu thập và vùng động

Ba prefab `NPC`, `GrowPoint` và `DynamicArea` đều có Model tại (-160, -120), collider kích thước 100 × 150 với tâm tại (160, 170). `Monster_Event.cs` chỉ xử lý tương tác cho NPC, quái và điểm thu thập. `GScene_DynamicArea.cs:85` gán loại riêng cho vùng động. Godot chỉ xét hai bảng NPC và điểm thu thập khi tìm mục tiêu cho thao tác này, tránh nhầm với vùng động khi trùng ID.

Theo `GScene_Actions.cs:28–149,311–434`, người chơi trong phạm vi 50 đơn vị có thể nói chuyện (50004) hoặc thu thập (50041). Ở xa hơn, nhân vật đi đến vị trí cách mục tiêu 45 đơn vị rồi kiểm tra lại. Nếu vị trí đó bị chặn, client thử đi đến điểm đích. Nếu cả hai vị trí đều bị chặn, chỉ nhánh thu thập hiện thông báo. NPC quay về phía người chơi trong 10 giây.

Chạy `godot --headless --path client --script "$PWD/scripts/test_contact_pick.gd"`. Bài thử dựng dữ liệu từ các gói 408, 50039 và 50050, kiểm tra hành động trả về trước khi gửi, các trường hợp bị chặn, hủy đi tự động và thay đối tượng. Chưa xác minh nhận phản hồi qua mạng hoặc các trạng thái riêng của Unity như nhảy.
