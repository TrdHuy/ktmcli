# Module `src` (gốc)

Trạng thái: game chạy bằng module này. `client_app.gd` là file lắp ráp duy nhất.

## Làm gì

`client_app.gd` dựng `flow`, `ui`, `game`, `infra` và nối chúng. `app/main.gd` chỉ gọi `module.gd` của gốc.

## Contract cung cấp

`Client` (một Node tự chạy) và `Snapshot` (trạng thái nhìn từ ngoài, cho bài kiểm). Hàm tạo: `static func make() -> Client`.

## Một khung hình

Thứ tự này là phần của contract, vì tin trong `Frame.events` chỉ có một lần:

1. `infra.connection().poll()` ra `Frame`; `flow.observe(Frame)`; `ui.screen().update(Frame)`.
2. `Frame.update.phase` vừa thành `ready`: `decorate()` cho `CONFIG` và `LOGIN`. Nội dung vừa sẵn sàng và `ui.screen().holding()` là false: `take_assets()` rồi `open()` cho `game` và `ui`.
3. Mỗi `Intent` của `ui`: `flow.decide()`. Được phép thì đưa cho `game` nếu op có trong `Controls.HANDLES`, còn lại cho
   `infra`. Xong mới đọc `ui.actions().surface()`, để bảng game thấy đúng là bảng đang mở.
4. Đổi phase vào `playing` hoặc `lost`: `game.simulation().change_region(infra.content().take_region())`.
5. `game.simulation().step()` ra ô nền cần, `infra.content().tiles()` ra ảnh, chép `Tiles.bare_shown` về
   `Wanted.bare_shown`, `game.simulation().draw()` ra `Scene`.
6. Lấy hết hàng đợi: lệnh của game sang `infra`, bảng của game sang `ui`, phiếu tải sang `infra`, hộp thoại của flow
   sang `ui`.
7. `ui.screen().draw(Scene)`, `infra.sound()`, `ui.screen().layout()`. Âm từ `ui.actions().take_sounds()` đưa từng tên cho
   `infra.sound().play()`, nhịp rung từ `take_vibration()` khác 0 thì đưa cho `infra.device().vibrate()`.

Trước khung đầu tiên: `infra.content().art(FIRST, app_version)` rồi `ui.screen().decorate()`, không chờ `start()`, vì hộp hỏi
mạng có thể đứng trước nó. `Launch.trace_portals` là true thì gọi `game.trace_portals()` trước `open()`.
`Launch.trace_panels` là true thì gọi `ui.trace_panels()`. Luôn đưa `Launch.vibration` và `Launch.calm` cho `ui.feel()`; thao tác
`save_feel` được phép thì đưa cho `infra.device().save_feel()`.

Tin nhắn thoại: câu báo mà `sound().voice()` trả thì đưa cho `ui.panels().notice()`; tin của `sound().take_recording()` đưa
nguyên cho `ui.panels().recording()`.

Sự kiện chạm: hỏi `ui.actions().hit()` ngay trong sự kiện đó, rồi `game.controls().touch()`. `click_ready` false (có bảng
đang mở) thì vẫn chuyển cú nhấn với `where = CONTROL`, và cú nhấc với `WORLD` đổi thành `CONTROL`; không chuyển sự kiện kéo.
Nhờ đó ngón đã nhấn trên bảng rồi kéo ra ngoài không bị hiểu là chạm vào cảnh. Đang xem bot mà không điều khiển thì không chuyển sự kiện chạm nào.

Chế độ khán giả: `Plan.spectate` thì gọi `game.watch()` và `ui.read_only()` trước khi kiểm nội dung, gọi
`infra.connection().watch()` ngay sau bước 2.

Điều khiển bot (KiemTheMobile#295): không module nào có hàm bật tắt. `infra` ghi `Frame.watch.grip`, `flow`, `game`, `ui` tự mở
hoặc khóa theo nó trong cùng khung hình. `Snapshot.spectating` giữ true suốt phiên, `Snapshot.driving` là `grip == MINE`. Gốc
chuyển sự kiện chạm khi không xem bot, hoặc khi đang `driving`.

## Quy tắc nối

- Bốn module không có port `@abstract` nào. Con đưa dữ liệu ra bằng hàng đợi, gốc lấy và chuyển.
- Hai kiểu cùng tên ở hai module (`Scene`, `Surface`, `Dialog`, `View`...) có cùng tên trường. Gốc chép tham chiếu bằng phép
  gán tường minh, không chép sâu.
- Gốc không quyết định luật chơi, không ghép dữ liệu bảng, không đặt chữ cho người chơi đọc.

## Test

- `tests/contract_test.gd`: bản giả lập nhỏ, và kiểm bốn module khớp nhau (mỗi thao tác có đúng một nơi nhận, hai bảng
  `PANELS` bằng nhau, các cặp kiểu cùng trường).
- `tests/criteria_test.gd`: tiêu chí xong. Tự chạy khi `module.gd` có `make()`.
- Chạy: `godot --headless --path client --script "$PWD/scripts/test_module_contracts.gd"`. Thêm `KTM_CRITERIA=1` để xem
  module còn thiếu gì.
- `scripts/test_client_app.gd` so cả client với `main.gd` trước đợt 3b (`native/baseline.py` tách ra `out/truoc-module`): cùng tin, cùng cử chỉ, so
  lệnh gửi ra, hộp thoại, bảng và cây nút. Phần chơi cần `out/http/v2`; `KTM_APP_SHOTS=<folder>` lưu ảnh hai bên.

Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
