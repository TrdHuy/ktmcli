# Tải gói và mã phản hồi HTTP

Đối chiếu Client `67914e664ec805c9083f71f6ee1431f7478e4325`. `KTDownloadManager.cs` phân biệt trạng thái hoàn thành, trạng thái lỗi và mã HTTP. Gói tải thành công phải có mã 200 và không có lỗi truyền. Trước đây Godot trả mảng rỗng cho mọi lỗi khiến một gói bị 404 cũng bị tải lại đến sáu lần.

| Điểm gọi | Unity | Godot |
|---|---|---|
| `UILoadingResources.cs:290,492` | Dừng khi ZIP hoặc tệp thường bị 404. Nhánh native bundle có xử lý riêng | Dừng ngay khi ZIP bắt buộc bị 404. Báo thiếu gói, thoát khi người chơi xác nhận |
| `Map_Download.cs:103` | Không thử lại nếu máy chủ trả 404. Xác nhận thông báo để thoát game | Dừng khi thiếu ZIP lưới hoặc ảnh, đóng phiên và chờ xác nhận thoát |
| `UIGameResDownload.cs:184–194` | Cho người chơi chọn tải lại | Trả lỗi cho hàng đợi tải ngoại tuyến, không ép thoát |
| `LoadLoadingResourceScreenImage.cs` | Đọc phản hồi HTTP vào bộ nhớ qua `ResourceReadRequest` | Trả byte cho bộ kiểm tra [ảnh nền](startup_image.md) |

`resource_request.gd` giữ mã phản hồi theo từng yêu cầu, cung cấp tiến độ trong lúc tải và bỏ tham chiếu đến yêu cầu khi hoàn tất. Luồng tải ZIP dùng tệp tạm và chỉ thay cache sau khi xác minh. Lỗi truyền khác và lỗi giải nén vẫn theo [số lần thử lại trước đó](zip.md).

Chạy `python3 scripts/test_resource_request.py --godot /đường/dẫn/godot` trên Linux. Godot 4.7.2 headless đã kiểm tra 200, 204, 404, 500, giới hạn kích thước, tệp tạm, mã phản hồi sau khi dùng cache và hành động xác nhận thoát. Máy chủ HTTP loopback đếm đúng một lượt cho từng gói bị 404 và hai lượt cho gói trả 500 rồi 200. Các bài thử ảnh nền và ZIP thật cũng đạt.

Khi đọc catalog đã kích hoạt, `ResourceReadRequest` dùng FileAccess trên `user://content/` cả ở nền tảng web. Lỗi đọc không phát sinh yêu cầu HTTP. Mã phản hồi là 0 để tách khỏi HTTP 200. Test Linux kiểm tra dữ liệu nhị phân, giới hạn dung lượng, đường dẫn vượt thư mục, đọc thất bại sau một lượt HTTP và số yêu cầu tới server.

Chưa chạy nhánh bộ nhớ ảo trong trình duyệt hoặc kiểm tra trực quan hộp thoại trên thiết bị. Bản native bundle còn được theo dõi riêng. Godot dùng số byte tải được theo khung hình. Chưa đo tương đương với chu kỳ báo tiến độ 0,1 giây của Unity.

## Đọc số đo mạng

Khi bật đo tải trên bản QA, `resource_request` ghi loại yêu cầu, trạng thái HTTP, thời gian và số byte quan sát được. Không ghi URL hay dữ liệu trả về. `firstObservedMs` là lúc luồng giao diện lần đầu thấy số byte tải về lớn hơn 0. `bodyMs` tính từ mốc đó tới khi nhận kết quả. Cả hai có thể là -1 nếu yêu cầu kết thúc trước khi lấy được mẫu, chẳng hạn một manifest nhỏ tải trong một khung hình. Đây là số đo theo khung hình, không dùng làm thời gian phản hồi byte đầu ở tầng TCP.

Chỉ số `networkMs` cộng các yêu cầu đã đo, gồm cả tải ảnh khởi động, manifest, ZIP và các lần thử lại. `bytes` có thể gồm phản hồi lỗi. Thời gian chờ trước lần thử kế tiếp nằm trong thời gian chờ của người chơi.
