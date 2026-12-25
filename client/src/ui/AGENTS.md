# Module `src/ui`

Trạng thái: có contract, chưa có hàm tạo. Phần cài đặt hiện nay là `view.gd` và các file cùng folder.

## Làm gì

Mọi thứ người chơi thấy trên lớp cảnh: màn khởi động, đăng nhập, HUD, bảng, hộp thoại; và hàng đợi thao tác.

## Contract cung cấp

Hàm tạo: `static func make() -> Ui`. `Ui` là Node, có ba phần:

| Phần | Việc | Tần suất |
|---|---|---|
| `Screen` | `update(Frame)`, `layout`, `draw(Scene)`; `open`, `decorate` | ba hàm đầu mỗi khung |
| `Panels` | Hiện bảng (`PanelView`), hộp thoại, dòng báo, trang tài khoản | theo sự kiện |
| `Actions` | Hàng đợi `Intent`; điểm chạm thuộc về đâu; `Surface` | `drain`, `surface` mỗi khung, `hit` theo chạm |

Không cần port nào.

## Contract dùng

`libs/gamedata`: `Frame`, `Assets`.

## Ghi chú cho người cài đặt

- Bảng có tên trong `PanelView.PANELS` chỉ vẽ theo `PanelView`. Bảng khác (gia tộc, bạn bè, phúc lợi, xếp hạng, chat, hồi
  sinh, câu hỏi của server...) đọc thẳng `Frame` trong `Screen.update()`.
- Ảnh, tên phái, chân dung lấy từ `Assets` đã nhận ở `open()`.
- Thao tác chỉ đổi giao diện không ra `drain()`: `top_function`, `bag_action`, `whisper`, `open_admin`, `token_remove`, xem hồ
  sơ người bên cạnh, và các dòng báo `token_notice`, `voice_notice`, `chat_warning`. Bảng tự gửi thao tác thật khi cần.
- Chạm vào radar ra `open_map`; bấm nút nói chuyện ra `talk_npc`; bấm nhãn gian hàng ra `visit_stall`.
- `read_only()` ẩn mọi nút thao tác của Túi đồ, Nhân vật, Kỹ năng.

## Điều cấm

- Không luật chơi, không gửi lệnh, không đọc file. Mật khẩu chỉ ở trong form, không ghi log.

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
