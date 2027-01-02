# Module `src/infra/network`

Trạng thái: đã có cài đặt. `gateway.gd` là cửa, `session.gd` giữ các bước đăng nhập và vào map, `driver.gd` giữ giao thức.

## Làm gì

Phiên với server game: đăng nhập, chọn nhân vật, vào map, gửi thao tác, nhận gói tin; cả chế độ khán giả, dịch vụ thoại và
nhật ký đo thời gian.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Gateway` | Node của phiên: `phase()`, `snapshot()` mỗi khung, `perform()`, các bước đọc map |
| `Speech` | Gửi và nhận tin nhắn thoại |
| `Trace` | Nhật ký `[KTMLoadPerf]` |

Hàm tạo khi cài xong: `static func make() -> Gateway`.

## Contract dùng

Không. Luật giao thức gọi thẳng lớp `Ktm*` của ktmcore.

Gói 50155 của chuỗi tân thủ (KiemTheMobile#517): hình dạng và cách gọi ghi ở `libs/gamedata/src/contract/dojo.gd`.

## Khi cài đặt

- Gộp folder `driver/` vào `network/` (quy tắc 6): `driver` chỉ `network` dùng và hai bên chung mọi trạng thái, nên không có
  gì để khai trong contract riêng.
- `Speech.send()` tự lấy mã, khu và tên nhân vật từ phiên. Phiên đổi trong lúc chờ thì kết quả bị bỏ.
- `Gateway.snapshot()` trả bảng như `session.gd` hiện nay, kèm `login_wait`. `connection.gd` của infra đổi nó thành `Frame`.

## Điều cấm

- Không đọc gói nội dung, không biết bảng hay cảnh.
- Không ghi mật khẩu, vé khán giả hay nội dung gói tin vào log.

Test: `scripts/test_module_contracts.gd`; phần giao thức do `scripts/test_core_*.gd` kiểm. Đổi `contract/` phải qua PR riêng
và owner duyệt (docs/architecture.md §3).
