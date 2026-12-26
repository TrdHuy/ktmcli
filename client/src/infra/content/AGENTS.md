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
- `progress` và `measure` là bảng bên gọi đưa vào, `Library` ghi tại chỗ để màn chờ đọc được mỗi khung hình.

- Món có tên hình không nằm trong gói: `item_art.gd` trỏ `IconBundleDir`, `Icon` của món sang hình khác lúc nạp gói, nên bên
  ngoài không cần biết. Bảng chọn ở `item_art.json` (`real` là hình thật, `borrowed` là hình tạm); trang bị không có trong bảng
  thì mượn món gần nhất. Danh sách từng món: `docs/item-art.tsv`, tạo lại bằng
  `godot --headless --path client --script $PWD/scripts/test_item_art.gd -- <world.zip> $PWD/docs/item-art.tsv`.

## Điều cấm

- Không biết phiên, phase hay nhân vật.
- Không đọc nguồn nội dung nào khác ngoài `origin` được đưa vào.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
