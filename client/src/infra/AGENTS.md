# Module `src/infra`

Trạng thái: có contract, chưa có hàm tạo. Phần cài đặt hiện nay là `services.gd` và các folder con.

## Làm gì

Mọi thứ đi ra ngoài tiến trình: server game, gói nội dung, loa và micro, thiết bị, trang web chứa game.

## Contract cung cấp

Hàm tạo: `static func make() -> Infra`. `Infra` là Node, có bốn phần:

| Phần | Việc | Tần suất |
|---|---|---|
| `Connection` | `poll` ra `Frame`; gửi lệnh; đăng nhập; vào xem bot | `poll` mỗi khung, còn lại theo sự kiện |
| `Content` | Kiểm và tải gói, ảnh theo màn, dữ liệu map, ô nền, phiếu tải | `tiles` mỗi khung, còn lại theo sự kiện |
| `Sound` | Tiếng cảnh, nhạc, tiếng nút, tin nhắn thoại | `mix`, `music` mỗi khung |
| `Device` | Điều kiện mở game, lề tai thỏ, mốc đo, trạng thái cho trang web | `margin`, `frame_drawn` mỗi khung |

`Command` ghi mọi lệnh gửi server và trường bắt buộc. Không cần port nào.

## Contract dùng

`libs/gamedata`: `Frame`, `Assets`.

## Ghi chú cho người cài đặt

- `Connection.poll()` điền `Frame` từ bảng `session()` hiện nay; tên trường trùng khóa cũ. Khóa `transfer` không ai ngoài
  infra đọc nên không có trong `Frame`.
- `gm_help`, `charge`, `rate`, `login_wait`, `loading` do `services.gd` thêm vào, cũng nằm ở `Frame.link`.
- Phiên thoại mở và đóng theo phase ở trong infra, bên ngoài không gọi.
- Bốn phần giữ đối tượng `Frame` cũ được, nhưng `Frame.events` phải mới ở mỗi khung.

## Điều cấm

- Không quyết định thao tác có được phép hay không (việc của flow); chỉ bỏ lệnh sai phase.
- Đang xem bot thì không gửi gói game và không gọi SDK. Vé, mật khẩu, token không ghi log.

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
