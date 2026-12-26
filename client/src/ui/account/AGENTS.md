# Module `src/ui/account`

Trạng thái: đã có cài đặt. `ui/` chỉ dùng qua `module.gd`.

## Làm gì

Mọi màn trước khi vào cảnh: đăng nhập, đăng ký, quên mật khẩu, chọn máy chủ, chọn và tạo nhân vật.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Entry` | Đăng nhập, chọn nhân vật, tạo nhân vật |
| `Servers` | Chọn máy chủ |
| `Access` | Đăng ký, quên mật khẩu, xác thực, mã kiểm tra |

Hàm tạo khi cài xong: `make() -> Entry`, `make_servers() -> Servers`, `make_access() -> Access`.

## Contract dùng

Không.

## Khi cài đặt

- Gộp folder `login/` vào `account/` (quy tắc 6): `account` không có gì ngoài nó.
- `servers.last_error` và signal `opened` của `form.gd` không còn ai đọc, bỏ cùng lúc.
- `ui/challenge.gd` đang mượn `login/challenge_time.gd` để đổi giây ra chữ. Bảng đó chỉ đếm từ 30 giây, tự đổi được.

## Chữ trên hình nền

Hình nền các màn này rất sáng. Chữ đặt trên hình phải có nền tối `plate()` hoặc viền `outline()` trong `controls.gd`, tương
phản tối thiểu 4,5:1. `scripts/test_login_contrast.gd` tính theo màu, `scripts/login_capture.gd` đo trên ảnh vẽ thật.

## Điều cấm

- Không biết phiên: `show_phase()` nhận phase và danh sách do `ui` đưa vào.
- Không ghi tài khoản, mật khẩu hay mã kiểm tra vào log.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
