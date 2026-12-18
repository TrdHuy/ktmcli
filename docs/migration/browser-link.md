# Kết nối WebSocket trong bản web QA

Bản Android và Linux tiếp tục dùng TCP qua cổng cục bộ. Khi chạy bản web, trình duyệt cần trang chủ cung cấp hai bảng tra theo khóa dạng `127.0.0.1:<cổng game>` trước lúc mở kết nối.

- `window.gatewayRoutes` ánh xạ từng khóa sang URL WebSocket trên loopback. Chỉ chấp nhận `ws` hoặc `wss`, địa chỉ `127.0.0.1` và cổng hợp lệ. Dùng `wss` nếu trang được phục vụ qua HTTPS.
- `window.gatewayTickets` là bảng tùy chọn chứa vé theo cùng khóa. Khi có vé, trình duyệt gửi hai giá trị giao thức con theo thứ tự `ktm` và vé. Không đưa vé vào URL, danh mục tài nguyên, mã nguồn hay log.

Máy chủ yêu cầu chuyển vùng chỉ cung cấp khóa tra trong cấu hình đã cho phép. Thiếu tuyến sẽ dừng kết nối. Mỗi kết nối chỉ mở một lần. Khi đóng, phần dữ liệu nhị phân đã nhận được đọc hết trước khi báo mất kết nối. Từng lượt xử lý tối đa 16 đoạn, mỗi đoạn tối đa 16 KiB. Thời hạn nhận byte đầu là 15 giây.

## Kiểm chứng

Chạy `"$G" --headless --path client -s "$PWD/scripts/test_browser_link.gd"` từ thư mục gốc. Bài kiểm thử mở hai đầu WebSocket trên Linux, xác minh dữ liệu nhị phân hai chiều, giới hạn đọc, từ chối bản tin văn bản và thời hạn kết nối. Hàng đợi lúc đóng và ngưỡng gửi 1 MiB dùng đối tượng giả lập.

Chạy `python3 scripts/test_browser_transport.py` với Node.js, `INPUT_ROOT` và `G` để đối chiếu thêm hàng đợi JavaScript gốc với Godot. Bản tin nhị phân rỗng không tiêu hao lượt đọc. Nếu nhận bản tin văn bản hoặc một bản tin quá 1 MiB sau dữ liệu hợp lệ, đầu nhận giữ phần hợp lệ cho đúng một lần đọc rồi báo lỗi. Phép thử lỗi dùng dữ liệu tổng hợp. Hàng đợi tính cả phần chưa đọc của bản tin trước. Khi một bản tin làm tổng vượt 1 MiB, client bỏ toàn bộ bản tin đó, đọc hết phần hợp lệ rồi báo đóng. Khi còn lượt đọc trống trong ngân sách 16 lượt, client xử lý dữ liệu cuối và báo đóng trong cùng khung hình. Nếu dùng đủ 16 lượt thì khung hình tiếp theo mới phát hiện hết dữ liệu.

Lệnh `python3 scripts/test_web_transport.py` so tám chuỗi sự kiện trên Chromium với JavaScript gốc và quy tắc đọc của C#. Nguồn sự kiện WebSocket giả lập giúp điều khiển thời điểm nhận dữ liệu. Lệnh kiểm tra tổng byte và trạng thái đóng từng khung hình. Dùng thêm bài test Gateway dưới đây để kiểm tra kết nối mạng cục bộ.

## Chạy trên Chromium với WebAssembly

Cần Godot 4.7.2, gói export template tương ứng, .NET SDK 8 có sẵn các gói NUnit trong cache và Python đã cài Playwright với Chromium. Đặt `INPUT_ROOT` tới thư mục chứa bản Client đã ghim và `G` tới Godot. Đặt `GODOT_TPZ` tới tệp export templates và `CHROMIUM` tới trình duyệt nếu dùng bản cài riêng.

```sh
python3 scripts/test_gateway.py
python3 scripts/test_web_gateway.py
python3 scripts/test_web_storage.py --godot "$G" --tpz "$GODOT_TPZ" --chromium "$CHROMIUM"
```

Hai bài Gateway chạy lại 14 kiểm thử NUnit và dùng mã Gateway gốc trên loopback, đổi đích biên dịch từ .NET 10 sang .NET 8 trong thư mục tạm. Bài web cần cổng HTTP 23881 trên 127.0.0.1. Trình duyệt nhận tuyến và vé tạm trong bộ nhớ, kiểm tra giao thức con, gửi 106, nhận 100 và 106 bị chia nhỏ, trao đổi thêm 65.539 byte rồi đóng và xác nhận kết nối cũ không dùng lại được. Đầu TCP là máy chủ mô phỏng.

Bài lưu dữ liệu đọc trực tiếp IndexedDB trước và sau khi tải lại, kiểm tra nhiều lượt ghi đồng thời, khi trình duyệt từ chối lưu và khi đọc trạng thái QA. Đây là hai cảnh kiểm thử riêng. Cần kiểm tra thêm giao diện game đầy đủ, ngưỡng nhận thật của trình duyệt, cấp vé và chuyển máy chủ với backend QA. Lượt Android dùng TCP.

## Tải tài nguyên trong bản web

Khi dùng Godot 4.7.2 trên Chromium, HTTPRequest có thể xóa tệp tạm trước khi phát tín hiệu hoàn tất kể cả khi máy chủ trả đủ byte. Riêng bản web nhận phản hồi có giới hạn, ghi tệp tạm bằng FileAccess rồi kiểm tra kích thước và SHA-256 trước khi cài. Chi phí bộ đệm phản hồi tạm tối đa một gói 64 MiB mỗi yêu cầu. Số đo bộ đệm ZIP và HTTP không đại diện cho tổng RAM của trình duyệt.

Bài thử lưu dữ liệu ở trên còn mở hai tab, nạp lại gói cache hỏng và đếm số lần tải. Khóa theo SHA ngăn hai tab tải trùng khi trình duyệt hỗ trợ Web Locks và CacheStorage. Việc dọn gói ít dùng chỉ áp dụng với cache web tạm. Kiểm tra biên 256 MiB dùng metadata giả lập, không ghi đầy ổ đĩa. Các ca sai mã băm, sai kích thước, từ chối quota và yêu cầu hết thời gian kiểm tra tính toàn vẹn của bản đang dùng.
