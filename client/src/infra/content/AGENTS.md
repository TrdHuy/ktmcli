# Module `src/infra/content`

Trạng thái: đã có cài đặt. `library.gd` là cửa của gói nội dung, `speakers.gd` của loa, `recorder.gd` của micro.

## Làm gì

Gói nội dung trên máy (kiểm, tải, mở, đọc ảnh, map và âm thanh), loa và micro.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Library` | Kiểm và tải nội dung, ảnh theo màn, map và ô nền, hình và tiếng theo yêu cầu, quà tải bản đồ |
| `Speakers` | Mọi tiếng phát ra loa, gồm nhạc |
| `Recorder` | Micro, nghe lại, phát tin nhắn thoại |

Hàm tạo khi cài xong: `make() -> Library`, `make_speakers() -> Speakers`, `make_recorder() -> Recorder`. Ba phần không gọi nhau.

## Contract dùng

Không.

## Khi cài đặt

- `Library` nhận lại phần đang nằm ở `services.gd`: giữ ảnh màn chọn nhân vật và bản đồ thế giới (`sprite_bundles.gd`), quà tải
  bản đồ (`offline_maps.gd`), ảnh màn đầu (`first_screen.gd`).
- Thứ tự việc khi vào map vẫn ở `infra`, vì nó xen kẽ với phiên và nhạc.
- Bộ hình giao diện (`regions/ui.json`, KiemTheMobile#315) là phần không bắt buộc: `updater.gd` tải cùng lúc với bước đọc cấu hình,
  chờ thêm tối đa `KIT_PATIENCE_MS`. Thiếu, hỏng hoặc quá hạn thì `visuals.kit` rỗng và ui dùng giao diện cũ. Màn mới cần nhóm
  hình khác thì thêm tên nhóm vào `GROUPS` của `interface_kit.gd`.
- Nhóm trong `EXTRAS` không ai chờ: tải nối sau `GROUPS`, có sẵn trong máy lúc mở nội dung thì dùng, tải xong muộn hơn thì
  lần mở sau dùng. Màn cần nhóm chưa có thì giữ giao diện cũ. Hỏng hay thiếu một nhóm không ảnh hưởng nhóm khác.
- `OPENING` là bốn hình cho màn mở đầu, đọc từ gói đã có trong máy theo `ui.json` của lần trước (`cache_store.gd`). Chỗ này chạy trước
  khi có mạng và trước khung hình đầu, nên không băm lại gói và không thêm hình khi chưa đo thời gian mở app.
- `progress` và `measure` là bảng bên gọi đưa vào, `Library` ghi tại chỗ để màn chờ đọc được mỗi khung hình.

## Điều cấm

- Không biết phiên, phase hay nhân vật.
- Không đọc nguồn nội dung nào khác ngoài `origin` được đưa vào.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
