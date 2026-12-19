# Điều khiển iPhone và cài game qua USB trên Linux

Đích kiểm thử là iPhone 8 Plus iOS 16.x, Linux x86_64 có systemd user.
Đã thử trên Ubuntu 24.04 với Python 3.12. Dùng tài khoản Apple test riêng do
Owner chọn. PlumeSign có thể thu hồi chứng chỉ khi hết hạn mức. Nếu máy đã
đăng nhập tài khoản khác, dừng trước khi ký và chọn lại tài khoản test.

## Thiết lập

Agent kiểm tra `lsusb`, `systemctl status usbmuxd`, `loginctl show-user "$USER" -p Linger`.
Cài gói thiếu bằng `sudo apt install usbmuxd libimobiledevice-utils libusbmuxd-tools curl zip unzip openssl python3`.
Owner nhập mật khẩu sudo trực tiếp nếu được hỏi. Nếu đã có usbmuxd, setup có
thể tải hai gói CLI qua apt và giải nén riêng khi thiếu lệnh.

Từ thư mục này chạy `bash setup.sh`. Script kiểm tra SHA-256 của go-ios 1.3.2,
PlumeSign 2.7.3 và WDA release 8.9.1, cài CLI vào `~/.local/bin/kt-ios`.
Thêm thư mục này vào PATH nếu cần. Với nhiều máy, dùng `idevice_id -l` rồi
`bash setup.sh --udid "$DEVICE_ID"`. Cấu hình mẫu ở config.example.json.
Cấu hình thật, IPA và trạng thái nằm trong `~/.local/share/kt-ios` (quyền 0700).
Giữ riêng khóa và phiên tại `~/.config/PlumeImpactor`. Không đưa vào Git hoặc log.

1. Owner mở khóa, chọn Tin cậy máy tính và nhập mật mã khi hỏi. Nếu pairing
   chưa hợp lệ, chạy lại setup sau xác nhận.
2. Khi script hiện mục Developer Mode, vào Cài đặt → Quyền riêng tư & Bảo mật
   → Chế độ nhà phát triển, bật, khởi động lại và xác nhận. Kiểm tra riêng
   Cài đặt → Nhà phát triển → Enable UI Automation. Tiếp tục bằng cùng lệnh setup.
3. Khi thiếu phiên, Owner chạy `kt-ios login` trong terminal tương tác, nhập
   Apple ID test, mật khẩu và OTP trực tiếp. Chạy lại setup. Nếu Apple trả lỗi
   SMS, kiểm tra đăng nhập trên thiết bị tin cậy rồi xác thực lại.
4. Khi iOS yêu cầu, vào Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị,
   chọn đúng nhà phát triển test và Tin cậy. Xác nhận automation nếu được hỏi.
   Nếu lần cài đầu đã dừng tại bước này, chạy `kt-ios renew`. Kiểm tra `kt-ios status`.

## Vận hành

Service tự chạy khi user đăng nhập. Với Linger=yes, user manager khởi động
từ lúc boot nếu thư mục home đã khả dụng. Cắm lại đúng iPhone và mở khóa
khi cần. Dịch vụ kiểm tra USB, gắn Developer Disk Image qua go-ios và quản lý
runwda cùng iproxy trên 127.0.0.1:8100. MJPEG không được forward.

- `kt-ios start`, `kt-ios stop`, `kt-ios restart` điều khiển unit của user.
- `kt-ios status`, `kt-ios log`, `kt-ios profile` cho biết kết nối và hạn UTC.
- `kt-ios screenshot --output /tmp/kiemthe-iphone.png` tạo file mới khi WDA sẵn sàng.
- `curl -fsS http://127.0.0.1:8100/status` kiểm tra HTTP. Tạo phiên WDA bằng
  POST /session với JSON `{"capabilities":{"alwaysMatch":{}}}`. Đọc window/size,
  orientation và source trong phiên trước khi POST /session/{id}/wda/tap với
  x,y theo UI points. POST /wda/homescreen với JSON `{}` để về Home.

Service kiểm tra hạn mỗi vòng khi máy có kết nối. Trong 24 giờ cuối, công cụ
tạo bản mới, kiểm tra UDID, bundle, team và hạn, ký cả XCTest, cài và thử
/status trước khi đổi liên kết current. Khi lỗi sau cài, công cụ thử cài lại
bản cũ còn hạn. Kiểm tra trạng thái thực tế sau lỗi hoặc khi rút cáp giữa chừng.
Lỗi cấp profile được ghi tại renewal-error và chặn yêu cầu Apple lặp lại.
Sau khi sửa lỗi hoặc đăng nhập lại, dùng `kt-ios renew` để thử lại.
Nếu WDA mất kết nối, kiểm tra cáp, khóa màn hình, Trust, cổng bận và log.
Dịch vụ thử lại sau 2 đến 60 giây. Dùng `systemctl --user disable --now kt-ios.service`
để tắt tự chạy. Để gỡ, sau khi tắt, xóa file unit trong ~/.config/systemd/user,
liên kết ~/.local/bin/kt-ios và chạy `systemctl --user daemon-reload`.
Gỡ WDA trên iPhone và xóa thư mục dữ liệu riêng khi không cần khôi phục nữa.

Chạy `python3 -B -m unittest -v test_ios test_game` để kiểm tra fixture ngoại tuyến.

## Build và cài game

Cần `gh` đã đăng nhập tài khoản có quyền chạy Actions trên `TrdHuy/ktmcli`. Cắm và mở khóa iPhone rồi chạy:

```sh
kt-ios-game              # commit mới nhất trên master
kt-ios-game 138          # commit mới nhất của một PR
kt-ios-game ten-nhanh    # một nhánh hoặc commit
kt-ios-game --file a.ipa # một IPA chưa ký có sẵn
kt-ios-game --status     # hạn chữ ký và kết quả gần nhất
```

Lệnh dùng lại bản build iOS của đúng commit. Nếu chưa có, lệnh gọi `build.yml` của ktmcli và chờ khoảng 20 phút.
IPA tải về phải khớp commit và SHA-256. Sau đó go-ios ký, cài đè và mở game. Hồ sơ Apple còn trên 48 giờ được dùng
lại. PR từ repo khác bị từ chối. Thêm `--download-only` nếu chỉ cần file IPA.

Game trên iPhone dùng tên gói `org.wayfarerlab.audit` của hồ sơ phát triển, khác tên gói phát hành `synclab.wayfarer`.

## Tự gia hạn game

Tài khoản Apple miễn phí cấp chữ ký 7 ngày. `kt-ios-game.timer` kiểm tra mỗi giờ và ký lại khi còn dưới 48 giờ. Cài đè
giữ dữ liệu app. Nếu game đang mở, lượt đó được hoãn cho tới khi còn dưới 2 giờ. iPhone cần cắm cáp và mở khóa.

PlumeSign dựa vào máy chủ anisette bên ngoài và đôi khi lỗi trước khi tới Apple. Riêng lỗi này được thử lại sáu lần cách
nhau một phút, rồi thử lại mỗi giờ. Lỗi từ Apple chờ 6 giờ. Nếu `kt-ios` đã dừng gia hạn WDA vì một lỗi không cần đăng
nhập, timer yêu cầu nó thử lại. Khi báo cần đăng nhập, Owner chạy `kt-ios login`.

Dùng `systemctl --user disable --now kt-ios-game.timer` để tắt tự gia hạn.

## Tránh chạm sai khi xoay máy

Giữ máy cố định và kiểm tra lại orientation, window/size và vị trí phần tử
ngay trước khi chạm. Nếu hướng, kích thước hoặc giao diện thay đổi, hủy thao tác
và lấy lại source. Ví dụ ở hướng dọc 414 × 736 points, ảnh 1242 × 2208 có tỷ lệ
3 px/point. Không dùng tọa độ ảnh trực tiếp hoặc dùng lại tọa độ dọc khi máy
nằm ngang. Kiểm tra bundle đang mở bằng GET /wda/activeAppInfo sau thao tác.

Trên SpringBoard nằm ngang, khung từ source có thể lệch so với ảnh đang hiển thị.
Ưu tiên đối chiếu trực tiếp ảnh hiện tại, xác nhận lại vùng nhãn mục tiêu
và hướng ngay trước khi chạm. Trong ca thử 2208 × 1242 px với cửa sổ 736 × 414,
tâm Đồng hồ ở (1416,198) px tương ứng (472,66) points. Đây là ví dụ theo bố cục
lúc thử, cần tìm lại trên mỗi máy. Sau khi mở ứng dụng, đọc lại hướng vì ứng dụng
có thể chuyển về dọc.
