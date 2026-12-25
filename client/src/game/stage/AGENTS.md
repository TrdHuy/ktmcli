# Module `src/game/stage`

Trạng thái: có contract, chưa có cài đặt. Phần vẽ còn nằm trong `game/actors/`, `field.gd` gọi thẳng.

## Làm gì

Vẽ cảnh: người, quái, NPC, cổng, đồ rơi, hiệu ứng, bóng, vũ khí phát sáng; chạy hoạt cảnh của đám đông.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Stage` | Cảnh và đám đông |
| `Trail` | Bóng mờ kéo theo khi lướt |

Hàm tạo khi cài xong: `make() -> Stage`, `make_trail() -> Trail`.

## Contract dùng

Không.

## Khi cài đặt

`game/actors/` hiện trộn hai việc. Tách như sau:

- Vẽ thì vào `stage/`: `sprites.gd`, `crowd.gd`, `monster_player.gd`, `timers.gd`, `portals.gd`, `equipment_glow.*`, `sprite_trail.gd`,
  `drop_draw.gd`, phần vẽ của `scene_marks.gd` và `effect_state.gd`, phần xem trước của `inspection.gd`.
- Trạng thái của từng nhân vật thì gộp vào `game/` (quy tắc 6): động tác, khống chế, tàng hình, lướt, thay đồ, chiêu, thứ tự xử lý.
  `field.gd` và chúng cùng đọc ghi một bảng cho mỗi nhân vật ở mỗi khung hình, nên không có ranh giới để khai contract.

`game/input/` và `game/math/` mỗi folder ba file, cũng gộp vào `game/`.

## Điều cấm

- Không đổi trạng thái của ai: chỉ đọc bảng game đưa vào. Ngoại lệ duy nhất là ghi bóng vào `trail`.
- Không biết phiên, lệnh hay luật chơi.

Test: `scripts/test_module_contracts.gd`; hình từng khung do `scripts/test_game_module.gd` so. Đổi `contract/` phải qua PR riêng
và owner duyệt (docs/architecture.md §3).
