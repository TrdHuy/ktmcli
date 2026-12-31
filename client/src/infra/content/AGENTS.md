# Module `src/infra/content`

Trạng thái: đã có cài đặt. `library.gd` là cửa của gói nội dung, `speakers.gd` của loa, `recorder.gd` của micro.

## Làm gì

Gói nội dung trên máy (kiểm, tải, mở, đọc ảnh, map và âm thanh), loa và micro.

## Contract cung cấp

| Kiểu | Việc |
|---|---|
| `Library` | Kiểm và tải nội dung, ảnh theo màn, map và ô nền, hình và tiếng theo yêu cầu, quà tải bản đồ |
| `Speakers` | Mọi tiếng phát ra loa, gồm nhạc và âm giao diện. Biến thể, giới hạn số tiếng, độ to từng âm theo `am.json` nằm ở đây |
| `Recorder` | Micro, nghe lại, phát tin nhắn thoại |
| `MapLayers` | Lớp tách rời của map (`layers.zip`): ô nền đã bỏ cây, vật lay, nước, chỗ đặt khói, đèn, hoa |

Hàm tạo khi cài xong: `make() -> Library`, `make_speakers() -> Speakers`, `make_recorder() -> Recorder`,
`make_layers(library: Library) -> MapLayers`. Ba phần đầu không gọi nhau. `MapLayers` tải và mở gói qua phần của `Library`, để vẫn chỉ một nơi ghi
`user://content`.

## Contract dùng

Không.

## Khi cài đặt

- `Library` nhận lại phần đang nằm ở `services.gd`: giữ ảnh màn chọn nhân vật và bản đồ thế giới (`sprite_bundles.gd`), quà tải
  bản đồ (`offline_maps.gd`), ảnh màn đầu (`first_screen.gd`).
- Thứ tự việc khi vào map vẫn ở `infra`, vì nó xen kẽ với phiên và nhạc.
- Bộ hình giao diện (`regions/ui.json`, KiemTheMobile#315) là phần không bắt buộc. `updater.gd` hỏi `ui.json` ngay khi catalog hợp lệ, gói nào
  chưa có trong máy thì tải luôn trong màn tải, có tiến độ, nên lần mở đầu đã đủ hình. Tải chậm vẫn chờ; chỉ khi `kit_patience_ms` trôi qua
  mà không thêm byte nào thì vào game bằng giao diện cũ, phần thiếu tải tiếp ở nền cho lần mở sau.
- `GROUPS` là nhóm phải có: thiếu thì `visuals.kit` rỗng và mọi màn dùng giao diện cũ. Nhóm trong `EXTRAS` thiếu hay hỏng không ảnh hưởng
  nhóm khác. Màn mới cần nhóm hình khác thì thêm tên nhóm vào `EXTRAS`. Tệp trong gói không phải hình hay font (shader, lưới, bảng số)
  được ghi theo tên đầy đủ để nơi dùng tự đọc.
- Nhóm `am` là âm giao diện (KiemTheMobile#416): `am.json` và các tệp WAV, không cần `ui.json`. Byte WAV đọc ở luồng nền cùng bộ hình,
  `interface_sounds.gd` dựng clip lúc `take()`. Sau đó `visuals.kit.am` chỉ còn bảng `am` của các âm dùng được, để `ui` biết gói có âm nào.
- Kiểm SHA và đọc bảng món chạy ở luồng nền (`kit_check.gd`), cùng lúc với bước đọc cấu hình. Byte của hình nằm lại trong
  gói tới khi `ui` cần.
- `opening.zip` là bốn hình của màn mở đầu, nằm sẵn trong app (khai trong `include_filter` của `export_presets.cfg`). Đọc trước khung hình
  đầu nên không thêm hình khi chưa đo thời gian mở app.
- Hình nhân vật có hai loại gói (KiemTheMobile#361): PNG, và ASTC 4x4 ở chỉ mục `layers-<động tác>.astc4x4.json`. `choose_profile()` chọn
  một lần cho cả lần mở game: `layers.json` có `"textures": {"astc4x4": 1}` và `keeps_astc()` thấy GPU giữ được ASTC. Thiếu chỉ mục, thiếu
  gói hay gói hỏng thì đúng gói đó dùng PNG, log có `TEXTURE_FALLBACK`. Bỏ khóa `textures` là lùi về PNG ở lần mở sau.
- `layer_part()` giữ 48 gói trang phục dùng gần nhất. Gói cũ hơn chỉ còn tham chiếu yếu: hình còn được vẽ thì lần hỏi sau nhận lại đúng hình đó,
  thôi vẽ thì tự trả bộ nhớ (KiemTheMobile#364). `components` chỉ cho biết 48 gói này, không phải mọi hình đang trong RAM.
- Quái, kỹ năng và hiệu ứng dùng chung lựa chọn đó (`sheet_index()`, `profiled_sheet()`): chỉ mục `units*.astc4x4.json`, `spells.astc4x4.json`,
  `auras.astc4x4.json`, gói có `clip.astc`, `poses.json`, `texture.json`. Thiếu chỉ mục hay gói thì lùi về PNG như nhân vật.
- `actors.zip` và `outfit.zip` có bản ASTC ở chỉ mục `base.astc4x4.json`. `pack_base()` gắn gói đó vào danh mục khi `source` trùng SHA-256 của
  gói PNG, nên đổi gói PNG mà quên tạo bản ASTC thì client dùng PNG. Lấy gói cần tải bằng `Catalog.pack()`, đừng đọc thẳng `doc.packs`.
- Đừng dùng `texture_get_format()` để biết GPU có giữ ASTC không: renderer Compatibility trả định dạng lúc tạo, kể cả khi đã giải nén ra RGBA.
- `layers` là khóa tùy chọn của `regions/<map>.json`, cùng dạng với `images`. Không có khóa thì `MapLayers.open()` trả rỗng ngay, không tải gì.
  Màn vào map không chờ gói này.
  Đã đo việc mở gói sớm trong màn vào map: cây động sớm hơn 0,16 giây, nên không làm.
- Gói không bắt buộc (`optional`) tải lúc đang chơi, nên SHA kiểm ở luồng nền (`pack_check.gd`).
- `layer_pack.gd` cài `MapLayers`, `layer_reading.gd` là phần đọc gói ở luồng nền. Lỗi nào cũng trả rỗng và in
  `SCENERY_FALLBACK map=<id> reason=<none|download|broken|format|limit|tile n>`; được thì in `SCENERY_READY`.
- `effects.json` và hai ảnh nước dùng gốc trên bên trái. `MapLayers` đổi sang Y hướng lên ở đây, bên ngoài không ai phải đổi. Chiều cao map
  là chiều cao `mask.webp` nhân `ti_le`.
- Vật lay là WebP có alpha, cỡ bất kỳ, nên không đi qua phép kiểm ô nền của `map_tiles.gd` (VP8 2048x2048 đục).
- Hàm chạy ở luồng nền phải khai kiểu mọi tham số và biến, không nhận Dictionary của luồng chính: Godot 4.7 có thể sập.
- `progress` và `measure` là bảng bên gọi đưa vào, `Library` ghi tại chỗ để màn chờ đọc được mỗi khung hình.
- Số byte đang tải so với cỡ gói trong danh mục, không dựa vào `Content-Length`: bản web không đọc được cỡ đó (KiemTheMobile#372).
  Lúc đọc map, `progress` đếm gói hình (`total` là 0 khi chưa có danh mục của map), `progress.music` đếm gói nhạc.

## Điều cấm

- Không biết phiên, phase hay nhân vật.
- Không đọc nguồn nội dung nào khác ngoài `origin` được đưa vào.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (docs/architecture.md §3).
