# Kết nối WebSocket trong bản web QA

Bản Android và Linux tiếp tục dùng TCP qua cổng cục bộ. Khi chạy bản web, trình duyệt cần trang chủ cung cấp hai bảng tra theo khóa dạng `127.0.0.1:<cổng game>` trước lúc mở kết nối.

- `window.gatewayRoutes` ánh xạ từng khóa sang URL WebSocket trên loopback. Chỉ chấp nhận `ws` hoặc `wss`, địa chỉ `127.0.0.1` và cổng hợp lệ. Dùng `wss` nếu trang được phục vụ qua HTTPS.
- `window.gatewayTickets` là bảng tùy chọn chứa vé theo cùng khóa. Khi có vé, trình duyệt gửi hai giá trị giao thức con theo thứ tự `ktm` và vé. Không đưa vé vào URL, danh mục tài nguyên, mã nguồn hay log.

Máy chủ yêu cầu chuyển vùng chỉ cung cấp khóa tra trong cấu hình đã cho phép. Thiếu tuyến sẽ dừng kết nối. Mỗi kết nối chỉ mở một lần. Khi đóng, phần dữ liệu nhị phân đã nhận được đọc hết trước khi báo mất kết nối. Từng lượt xử lý tối đa 16 đoạn, mỗi đoạn tối đa 16 KiB. Thời hạn nhận byte đầu là 15 giây.

## Kiểm chứng

Chạy `"$G" --headless --path client -s "$PWD/scripts/test_browser_link.gd"` từ thư mục gốc. Bài kiểm thử mở hai đầu WebSocket trên Linux, xác minh dữ liệu nhị phân hai chiều, giới hạn đọc, từ chối bản tin văn bản và thời hạn kết nối. Hàng đợi lúc đóng và ngưỡng gửi 1 MiB dùng đối tượng giả lập.

Còn phải xác nhận tích hợp trang web và gateway, giới hạn bộ đệm nhận thực tế trên trình duyệt, cấp vé và chuyển máy chủ với backend QA. Lượt Android chỉ kiểm tra đường TCP.
