# Module `src/game`

Trạng thái: có contract, chưa có hàm tạo. Phần cài đặt hiện nay là `field.gd` và các file cùng folder.

## Làm gì

Mô phỏng và vẽ cảnh, cử chỉ, tự đánh, và ghép dữ liệu cho các bảng cần luật chơi (túi đồ, cửa hàng, cường hóa...).

## Contract cung cấp

Hàm tạo: `static func make() -> Game`. `Game` là Node, có ba phần:

| Phần | Việc | Tần suất |
|---|---|---|
| `Simulation` | `open`, `change_region`, `step(Frame)` ra ô nền cần, `draw(ảnh)` ra `Scene` | `step`, `draw` mỗi khung |
| `Controls` | Nhận chạm và thao tác; ra hàng đợi `Order` (lệnh gửi server) và `View` (bảng) | hàng đợi lấy mỗi khung, thường rỗng |
| `Loads` | Phiếu tải ra, dữ liệu vào | lấy mỗi khung, thường rỗng |

Không cần port nào. `Surface` là những gì game cần biết về màn hình, gốc chép từ ui.

## Contract dùng

`libs/gamedata`: `Frame`, `Assets`.

## Ghi chú cho người cài đặt

- Phần ghép dữ liệu bảng trong `main.gd` (`process_windows`, `produce`, `change_tree`, `show_shells`, `receive_prayer`,
  `refresh_nearby`, `item_context`...) chuyển vào đây, ra `View`.
- `View` mở bảng khi có thao tác hoặc server gửi; bảng đang mở (`Surface.panels`) thì gửi lại khi dữ liệu đổi. Không gửi mỗi
  khung hình nếu dữ liệu không đổi.
- `field.render()` đang chép sâu cả bảng trạng thái mỗi khung vì `main.gd` sửa bảng đó. Với contract này không ai ngoài
  game sửa `Scene.state`, nên bỏ được phép chép.

## Điều cấm

- Không gọi mạng, không đọc file, không biết `ui` hay `infra`.
- Sau `watch()` không tạo `Order` nào.
- Không mở hộp thoại hệ thống (việc của flow).

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
