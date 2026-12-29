# Module `src/game/stage`

Trạng thái: đã có cài đặt. `stage.gd` là cửa của cảnh, `sprite_trail.gd` là bóng của một nhân vật.

## Làm gì

Vẽ cảnh: người, quái, NPC, cổng, đồ rơi, hiệu ứng, bóng, vũ khí phát sáng; chạy hoạt cảnh của đám đông.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Stage` | Cảnh và đám đông |
| `Trail` | Bóng mờ kéo theo khi lướt |
| `Prop` | Dữ liệu một cây, tre, lau hoặc cờ; vào cảnh qua `frame.scenery` của `Stage.render()` |
| `Air` | Khói, quầng đèn, cánh hoa, trên cảnh |

Hàm tạo khi cài xong: `make() -> Stage`, `make_trail() -> Trail`, `make_air() -> Air`.

## Contract dùng

Không.

## Khi cài đặt

`game/actors/` hiện trộn hai việc. Tách như sau:

- Vẽ thì vào `stage/`: `sprites.gd`, `crowd.gd`, `monster_player.gd`, `timers.gd`, `portals.gd`, `equipment_glow.*`, `sprite_trail.gd`,
  `drop_draw.gd`, phần vẽ của `scene_marks.gd` và `effect_state.gd`, phần xem trước của `inspection.gd`.
- Trạng thái của từng nhân vật thì gộp vào `game/` (quy tắc 6): động tác, khống chế, tàng hình, lướt, thay đồ, chiêu, thứ tự xử lý.
  `field.gd` và chúng cùng đọc ghi một bảng cho mỗi nhân vật ở mỗi khung hình, nên không có ranh giới để khai contract.

`game/input/` và `game/math/` mỗi folder ba file, cũng gộp vào `game/`.

`props.gd` giữ vật đang thấy, độ mờ của tán và cách vẽ. Có `frame.scenery` thì mọi mục trong cảnh xếp theo chỗ chân thật; không có thì
xếp như Unity. Vật và người cùng chỗ chân thì vật nằm sau.

Vật lay (`Prop`): vẽ trong cùng `_draw()` với nhân vật, mỗi vật một `draw_multimesh`, độ lay nằm trong shader chung với
`equipment_glow.gdshader`, tham số từng vật đi qua `INSTANCE_CUSTOM` như vũ khí phát sáng. Đo ở KiemTheMobile#368, 15 cây và 60 nhân vật:
cách này thêm khoảng 0,1 ms script mỗi khung, uốn lưới bằng GDScript thêm khoảng 1,5 ms, tách mỗi cây một CanvasItem thêm khoảng 0,25 ms
và phải cắt danh sách vẽ thành nhiều đoạn.

`air.gd` tính mỗi hình khói, đèn, cánh hoa thẳng từ thời gian, không giữ hạt nào giữa hai khung. `air_sheet.gd` tô ba loại hình đó vào
một ảnh ở luồng nền lúc mở map, nên cả lớp vẽ chung một ảnh.

## Điều cấm

- Không đổi trạng thái của ai: chỉ đọc bảng game đưa vào. Ngoại lệ duy nhất là ghi bóng vào `trail`.
- Không biết phiên, lệnh hay luật chơi.

Test: `scripts/test_module_contracts.gd`; hình từng khung do `scripts/test_game_module.gd` so. Đổi `contract/` phải qua PR riêng
và owner duyệt (docs/architecture.md §3).
