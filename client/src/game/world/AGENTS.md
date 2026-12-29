# Module `src/game/world`

Trạng thái: đã có cài đặt. `ground.gd` là cửa của mặt đất, `trip.gd` là cửa của đường đi.

## Làm gì

Map đang đứng và đường đi: ô đi được, vùng khuất, ô nền, tìm đường trong map và giữa các map.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Ground` | Nền của một map: đi lại, vùng khuất, chọn và vẽ ô nền |
| `Trip` | Một chuyến đi qua nhiều map |
| `Water` | Nước chảy trên nền, giữa `Ground` và cảnh |

Hàm tạo khi cài xong: `make() -> Ground`, `make_trip() -> Trip`, `make_water() -> Water`.

## Contract dùng

Không. Luật tìm đường gọi thẳng `KtmNavigation`, `KtmSpatial`, `KtmTravel`.

## Khi cài đặt

- `follow.gd` (camera đi theo nhân vật) và `map_points.gd` (chỗ đứng của NPC, quái, điểm hái) chỉ `game` dùng: chuyển lên `game/`.
- `route.gd`, `graph.gd`, `priority.gd`, `obstacle_marks.gd` là bản GDScript cũ của phần đã chuyển sang ktmcore, chỉ còn test gọi:
  bỏ khỏi `client/`.
- `Trip.tick()` nhận danh sách đồ chứ không nhận túi đồ: chỉ cần biết còn vật phẩm truyền tống hay không.

- `Water` và `Ground` không gọi nhau, `game` đưa `tiles()` và `positions()` của `Ground` sang. Hình nước lấy từ ô nền, có chỗ phải đọc
  sang ô bên cạnh. Shader nằm trong client. `water.gd` chia ô nước thành nhóm quanh 2x2 ô nền, mỗi nhóm một lớp con; `water.gdshader` tính
  dòng chảy trong hệ của ảnh map (Y hướng xuống), giống bản web đã duyệt.

## Điều cấm

- Không biết nhân vật, quái hay phiên. Không gửi lệnh.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
