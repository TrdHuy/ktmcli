# Module `src/game/world`

Trạng thái: có contract, chưa có cài đặt. `field.gd` còn gọi thẳng các file trong folder này.

## Làm gì

Map đang đứng và đường đi: ô đi được, vùng khuất, ô nền, tìm đường trong map và giữa các map.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Ground` | Nền của một map: đi lại, vùng khuất, chọn và vẽ ô nền |
| `Trip` | Một chuyến đi qua nhiều map |

Hàm tạo khi cài xong: `make() -> Ground`, `make_trip() -> Trip`.

## Contract dùng

Không. Luật tìm đường gọi thẳng `KtmNavigation`, `KtmSpatial`, `KtmTravel`.

## Khi cài đặt

- `follow.gd` (camera đi theo nhân vật) và `map_points.gd` (chỗ đứng của NPC, quái, điểm hái) chỉ `game` dùng: chuyển lên `game/`.
- `route.gd`, `graph.gd`, `priority.gd`, `obstacle_marks.gd` là bản GDScript cũ của phần đã chuyển sang ktmcore, chỉ còn test gọi:
  bỏ khỏi `client/`.
- `Trip.tick()` nhận danh sách đồ chứ không nhận túi đồ: chỉ cần biết còn vật phẩm truyền tống hay không.

## Điều cấm

- Không biết nhân vật, quái hay phiên. Không gửi lệnh.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
