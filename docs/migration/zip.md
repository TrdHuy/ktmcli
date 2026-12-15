# Đối chiếu luồng đọc ZIP

Mốc Unity là Client `67914e664ec805c9083f71f6ee1431f7478e4325`. [Kiểm kê plugin](plugins.md) phân loại 28 tệp SharpZLib theo đường phụ thuộc từ `ZipInputStream`, `ZipEntry`, `ZipStrings`. Bốn điểm gọi bên dưới đều đọc ZIP. Tên tệp dùng UTF-8 theo `MainGame.cs:166`. Chưa thấy game gọi hàm nén thư mục.

| Điểm gọi Unity | Cách đọc của Godot | Kiểm tra |
|---|---|---|
| `UILoadingResources.cs:572` trên WebGL | `archive.gd` mô phỏng giải nén theo lượt ghi 256 KiB | So SHA-256 từng tệp sau mỗi lần giải nén hoàn tất với Python zipfile, kiểm tra số lượt nhường khung hình |
| `UILoadingResources.cs:591` trên nền tảng khác | `archive.gd` hỗ trợ giải nén đồng bộ. Game chạy `updater.start` và `asset_loader.load_set`, đọc trực tiếp ZIP đã xác minh trong cache | Gói actors bị cắt ngắn, tải lại thành công, đổi phiên bản sai SHA-256 vẫn dùng được phiên bản cũ |
| `UIGameResDownload.cs:222` | `offline_maps.listing` và `download` dùng `updater.ensure`, kiểm tra lưới và danh sách ảnh trước khi bỏ bản đồ khỏi hàng chờ | Gói đúng kích thước nhưng sai một byte bị từ chối, không giữ tệp tạm. Gọi lại thành công và danh sách tải trống |
| `Map_Download.cs:146` | `updater.load_region`, `region.unpack` và `asset_loader.switch_images` | Tải lại lưới sau lỗi, đọc ô ảnh 2048 × 2048 và mở lại từ cache |

## Chạy lại trên Linux

Cần `out/http/v2` và `out/regions` đã build từ cùng bộ tài nguyên. Chạy `python3 scripts/test_resource_zip.py --godot /đường/dẫn/godot --assets out`. Script tự mở HTTP trên loopback bằng cổng trống và dùng thư mục Godot tạm. Không dùng cache của người chơi.

Đã chạy với Godot 4.7.2 headless, gói world, actors, outfit và hai gói lưới, ảnh của map 6. Cả ba nhóm kiểm thử đều đạt. Gói bổ sung có tên tiếng Việt, thư mục lồng nhau, tệp rỗng và tệp nén qua hai lượt ghi. Bài thử còn từ chối ZIP mất phần cuối, tên trùng không phân biệt hoa thường và đường dẫn ra ngoài thư mục.

Giới hạn của bằng chứng là đọc tài nguyên và giải mã ảnh. Bài thử không kết nối máy chủ game hoặc kiểm tra hộp thoại lỗi. `ZIPReader.read_file` đọc nguyên từng mục trước khi ghi từng phần, nên số lượt ghi không chứng minh mức RAM hoặc thời gian khung hình tương đương Unity. Tải lại trong bài thử do mã kiểm thử gọi. Cần đối chiếu thêm cơ chế tự thử lại của Unity khi tải bắt buộc và vào bản đồ.
