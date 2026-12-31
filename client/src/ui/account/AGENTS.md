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
| `Quick` | Thẻ tài khoản nhanh: chọn, thêm, xóa tài khoản đã nhớ, vòng chờ khi đang đăng nhập |

Hàm tạo khi cài xong: `make() -> Entry`, `make_servers() -> Servers`, `make_access() -> Access`,
`make_quick() -> Quick`.

## Contract dùng

Không.

## Khi cài đặt

- Gộp folder `login/` vào `account/` (quy tắc 6): `account` không có gì ngoài nó.
- `servers.last_error` và signal `opened` của `form.gd` không còn ai đọc, bỏ cùng lúc.
- `ui/challenge.gd` đang mượn `login/challenge_time.gd` để đổi giây ra chữ. Bảng đó chỉ đếm từ 30 giây, tự đổi được.

## Chữ trên hình nền

Hình nền các màn này rất sáng. Chữ đặt trên hình phải có nền tối `plate()` hoặc viền `outline()` trong `controls.gd`, tương
phản tối thiểu 4,5:1. `scripts/test_login_contrast.gd` tính theo màu, `scripts/login_capture.gd` đo trên ảnh vẽ thật.

## Bộ hình Thủy Mặc

`ui` đặt `theme` cho `Entry`, `Access` và `Servers` trước `decorate()`. Trong đó mỗi món là một icon và một stylebox cùng tên, kiểu `ThuyMac`, tra
bằng `ink.gd`. Không có `theme` thì các màn giữ hình cũ. `dress(theme)` chỉ thay hình, font, màu; vùng bấm giữ nguyên.
Riêng ba thẻ Đăng nhập, Đăng ký, Quên mật khẩu có bố cục khác (KiemTheMobile#433): hai thẻ nằm ngang đầu khung giấy, "Quên mật khẩu?" cạnh ô ghi nhớ,
ô mật khẩu có nút hiện chữ khi gói có `mat_hien` và `mat_an`. Mật khẩu máy đã nhớ thì không hiện nút này.
Chấm trạng thái ở màn chọn máy chủ vẫn lấy từ hình cũ vì bộ mới chỉ có chấm đỏ.

## Thẻ Tài khoản nhanh

`quick.gd` chỉ vẽ danh sách và phát sự kiện. `ui/view.gd` nối vào phiên: đang đăng nhập thì gọi `set_waiting()`, vòng chờ hiện ngay ở dòng đó
thay cho hộp chờ của `flow`; phiên về lại màn đăng nhập thì tắt. Xóa phải qua hộp hỏi lại, đồng ý rồi thì gọi `Entry.forget()` để ô đăng nhập không còn giữ tài khoản đó. Máy không có kho khóa thì không hiện thẻ.

## Nhân vật ở màn chọn và tạo

- `role_intro.gd` phát nhân vật. Dữ liệu có `waves` thì giao cho `live_role.gd` (một tấm tranh, shader uốn theo đồng hồ), còn
  lại thì lật khung như Unity.
- Chỗ đứng (`stand`, `base`) nằm trong dữ liệu và khớp với nền `role_intro_scene.png` của cùng gói. Đổi nền thì đổi theo.
- Hình dựng ở repo Sketch, `UI/ThuyMac/nhan-vat-dong`. `scripts/live_role.py` chép vào thư mục ảnh của gói `intro`.

## Điều cấm

- Không biết phiên: `show_phase()` nhận phase và danh sách do `ui` đưa vào.
- Không ghi tài khoản, mật khẩu hay mã kiểm tra vào log.
- `Quick` không nhận và không giữ mật khẩu.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
