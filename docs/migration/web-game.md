# Xuất game Web và kiểm tra màn đăng nhập

Dùng Godot 4.7.2 và bộ template cùng phiên bản. Đặt `GODOT` trỏ tới trình biên tập và `GODOT_TPZ` trỏ tới tệp template. Chạy tại thư mục gốc của repo.

```sh
python3 scripts/export_web.py --output out/web-debug
python3 scripts/export_web.py --output out/web-release --release
```

Chọn thư mục đích mới hoặc trống. Script lấy nội dung hiện có của các tệp Git đang theo dõi trong `client/`, tạo preset Web đơn luồng trong thư mục tạm và xuất cảnh chính `main.tscn`. Gói Web giữ địa chỉ tải tài nguyên của ứng dụng. Khi phục vụ riêng, cần cung cấp dịch vụ tài nguyên tương ứng. Bản release tắt quan sát trình duyệt dành cho QA.

## Kiểm tra cục bộ

Dùng môi trường Python có Playwright và Chromium. Có thể đặt `CHROMIUM` trỏ tới trình duyệt đã cài. Chuẩn bị bộ dữ liệu của cùng một lượt build gồm `out/http/v2/` và `out/regions/`. Phần regions cần `music.json` cùng gói nhạc đăng nhập mà mục `login` khai báo.

```sh
python3 scripts/test_web_game.py --assets out/http/v2
```

Bài test tự xuất bản debug tạm, mở Chromium với hồ sơ mới và chuyển các yêu cầu tài nguyên về máy chủ HTTP cục bộ dùng cổng riêng. Test kiểm tra catalog, ảnh tải, ba gói bắt buộc, nhạc và màn đăng nhập. Mỗi tệp chỉ được tải một lần. Test dừng trước khi gửi dữ liệu tài khoản. Thư mục build và hồ sơ trình duyệt tạm được dọn khi kết thúc.
