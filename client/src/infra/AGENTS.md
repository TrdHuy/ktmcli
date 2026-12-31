# Module `src/infra`

Trạng thái: có contract và hàm tạo. `infra.gd` lắp ráp, bốn file `connection.gd`, `content.gd`, `sound.gd`, `device.gd`
bọc `services.gd` và các folder con.

## Làm gì

Mọi thứ đi ra ngoài tiến trình: server game, gói nội dung, loa và micro, thiết bị, trang web chứa game.

## Contract cung cấp

Hàm tạo: `static func make() -> Infra`. `Infra` là Node, có bốn phần:

| Phần | Việc | Tần suất |
|---|---|---|
| `Connection` | `poll` ra `Frame`; gửi lệnh; đăng nhập; vào xem bot | `poll` mỗi khung, còn lại theo sự kiện |
| `Content` | Kiểm và tải gói, ảnh theo màn, dữ liệu map, ô nền, phiếu tải | `tiles` mỗi khung, còn lại theo sự kiện |
| `Sound` | Tiếng cảnh, nhạc, âm giao diện, tin nhắn thoại | `mix`, `music` mỗi khung |
| `Device` | Điều kiện mở game, lề tai thỏ, rung, hai cài đặt nhớ trên máy, mốc đo, trạng thái cho trang web | `margin`, `frame_drawn` mỗi khung |

`Command` ghi mọi lệnh gửi server và trường bắt buộc. Không cần port nào.

## Contract dùng

`libs/gamedata`: `Frame`, `Assets`.

## Ghi chú cho người cài đặt

- `Connection.poll()` điền `Frame` từ bảng `session()` hiện nay; tên trường trùng khóa cũ. Khóa `transfer` không ai ngoài
  infra đọc nên không có trong `Frame`.
- `gm_help`, `charge`, `rate`, `login_wait`, `loading` do `services.gd` thêm vào, cũng nằm ở `Frame.link`.
- `save_guide` không ra mạng: `services.gd` ghi vào `user://guide-progress.json` qua `guide_progress.gd`, rồi `Hero.guide_progress`
  đổi theo. Kịch bản (`Assets.guides`) là `tutorial.json` trong gói hình `huong-dan` của bộ giao diện.
- Phiên thoại mở và đóng theo phase ở trong infra, bên ngoài không gọi.
- Bốn phần giữ đối tượng `Frame` cũ được, nhưng `Frame.events` phải mới ở mỗi khung.

- `Device.mark(step, detail)` nhận các mốc: `first_screen`, `scene_config_loaded`, `presentation_begin` (không có detail),
  `login_ui_ready` (kết thúc chặng khởi động), `reveal` và `move` (detail là vị trí nhân vật, Vector2), `blocked` (detail là
  lý do chưa mở màn map, String). `move` gọi mỗi khung khi đang chơi, infra tự bỏ qua khi không chờ bước đi đầu tiên.

- `Job.Kind.SCENERY` gọi `MapLayers.open()`. Khi `Tiles.bare` là true, `tiles()` hỏi `MapLayers.tiles()` cho các ô có trong `tile_ids()`: đủ thì
  trả bộ đó, `Library` chỉ còn lo ô không có trong gói, và đặt `bare_shown`. Chưa đủ thì `Library` trả mọi ô như thường. Ô bỏ cây hỏng không phải là map hỏng, không được đưa người chơi ra khỏi map.
- Đổi map thì gọi `MapLayers.close()` ngay. `Tiles.bare` về false thì giải nén ô thường ở luồng nền, vẫn trả ô bỏ cây với `bare_shown`, đủ ô rồi
  mới đóng: giải nén ngay trong khung làm tablet khựng 0,3 giây.

## Điều cấm

- Không quyết định thao tác có được phép hay không (việc của flow); chỉ bỏ lệnh sai phase.
- Đang xem bot thì không gửi gói game khi `Frame.watch.grip` khác `MINE`, và không bao giờ gọi SDK. Vé, mật khẩu, token không ghi log.

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`; `scripts/test_infra_module.gd` so `Frame`
với `session()` trên luồng xem bot ghi sẵn (`KTM_FRAME_COST=1` in thời gian tạo Frame). Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
