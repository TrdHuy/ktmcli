# Module `src/game`

Trạng thái: có contract và hàm tạo. `client/app/main.gd` chưa dùng module này (chuyển ở đợt 3b); tới lúc đó mỗi luật nằm ở
cả hai nơi, sửa một bên phải sửa cả bên kia.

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

`libs/gamedata`: `Frame`, `Assets`. Module con `camera`: `Camera`.

## Cài đặt

`game_node.gd` dựng và nối các phần, `game_simulation.gd` giữ thứ tự một khung hình, `desk.gd` giữ dữ liệu khung hình và ba
hàng đợi đi ra. Mỗi file `*_desk.gd` nhận một nhóm thao tác và ghép dữ liệu cho bảng của nhóm đó; `field.gd` giữ mô phỏng.

| File | Nhóm |
|---|---|
| `touch_desk.gd` | Chạm, kéo, nút kỹ năng |
| `travel_desk.gd` | Đi lại, tư thế, bản đồ, nhiệm vụ |
| `target_desk.gd` | Mục tiêu, người xung quanh, NPC, gian hàng |
| `skill_desk.gd` | Kỹ năng, tự đánh, thuốc nhanh, thiết lập |
| `bag_desk.gd` | Túi, chi tiết món, ví, kho, mua bán |
| `forge_desk.gd` | Cường hóa, chế tạo, cửa sổ nhập đồ |
| `hero_desk.gd` | Bảng Nhân vật, tổ đội, bang, thư |
| `event_desk.gd` | Vỏ sò, vòng quay, cầu nguyện, quà bản đồ |

- Đổi thứ tự trong `game_simulation.gd` là đổi thứ tự lệnh gửi server. Chạy `scripts/test_game_module.gd` trên máy có
  `out/http/v2` để so từng lệnh, từng bảng với `main.gd`.
- `entry_gate.gd` và `stance.gd` là bản thay thế của `actors/map_entry.gd` và `actors/stance_request.gd`, vì file ở đây không
  được gọi vào `actors/`. Đợt 3b xóa hai bản cũ.
- Cảnh nằm dưới lớp của module con `camera/`; chỗ gắn là `place()` trong `game_node.gd`, mức hậu kỳ do `game_simulation.gd`
  đặt mỗi khung.
- Hai ô thuốc nhanh có bản riêng trong `skill_desk.gd`: đổi ô chỉ gửi server sau 5 giây, trong lúc đó `Frame` còn bản cũ.

## Quy ước dữ liệu ra

- `View` mở bảng khi có thao tác hoặc server gửi; bảng đang mở (`Surface.panels`) thì gửi lại khi dữ liệu đổi. Không gửi mỗi
  khung hình nếu dữ liệu không đổi.
- `Scene.state` dùng chung các danh sách với cảnh, chỉ lớp ngoài là bản riêng. Bên đọc không sửa và không giữ sang khung sau.

- Không sửa bảng nào trong `Frame`, kể cả `hero.auto_config`: cần đổi thì giữ bản riêng rồi gửi `Order`.

## Điều cấm

- Không gọi mạng, không đọc file, không biết `ui` hay `infra`.
- Sau `watch()` không tạo `Order` nào.
- Không mở hộp thoại hệ thống (việc của flow).

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
