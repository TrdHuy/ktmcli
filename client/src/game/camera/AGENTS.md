# Module `src/game/camera`

Trạng thái: có contract và hàm tạo. `camera_node.gd` bọc `mobile.gd`, vì `client/app/main.gd` còn gọi thẳng `mobile.gd` tới
đợt 3b.

## Làm gì

Hậu kỳ của cảnh: phủ sáng vùng chói theo mức trong Thiết lập. Module con của `game`; ngoài `game` không ai gọi.

## Contract cung cấp

`Camera` (một Node): `world()` là lớp để gắn cảnh, `configure(quality)` đổi mức. Hàm tạo: `static func make() -> Camera`.

## Contract dùng

Không.

## Điều cấm

- Không biết map, nhân vật hay `Frame`: mức do `game` tính (0 khi chưa vào map).
- Không vẽ lên lớp của `ui`.

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Phép lọc và màu do
`client/tests/mobile_post.gd` kiểm. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
