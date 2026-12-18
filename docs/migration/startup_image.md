# Ảnh nền tải tài nguyên

Theo `MainGame.cs:243–270,322–365` tại mốc Client `67914e664ec805c9083f71f6ee1431f7478e4325`, ảnh có thể đổi độc lập với các gói. Khi cần cập nhật, phải lấy được ảnh trước khi tải các gói. Xem thêm nhánh chỉ đổi ảnh trong `MainGame.cs:453–463`. `LoadLoadingResourceScreenImage.cs` dùng cache riêng trên Android và Windows, cho phép sao chép từ bản cũ sau khi đối chiếu MD5. Khi thất bại, trò chơi dừng cập nhật và yêu cầu khởi động lại.

| Tình huống | Hành vi Godot |
|---|---|
| Đã có đủ gói bắt buộc, MD5 ảnh giữ nguyên | Không yêu cầu ảnh. So sánh bỏ qua chữ hoa và chữ thường |
| Chỉ đổi MD5 ảnh | Lấy ảnh mới trước khi kích hoạt catalog, giữ nguyên các ZIP. Nếu thất bại thì giữ catalog và ảnh cũ |
| Có gói thiếu | Lấy `catalog.loading` trước các gói. Ảnh riêng không cộng vào số gói tải |
| Android, Windows | Đọc cache riêng, sau đó tìm PNG trong ZIP thế giới đang dùng. Chỉ nhận ảnh khớp kích thước, MD5 và SHA-256 |
| Thiết bị khác hoặc không có ảnh hợp lệ | Tải `loading.png`, kiểm tra, giải mã và thay tệp tạm sau khi ghi thành công |
| Tải, giải mã hoặc lưu thất bại | Giữ ảnh cũ, dừng cập nhật và hiển thị nút thoát |
| Catalog cũ | Đọc `download_back.png` trong `world.zip` như phiên bản trước |

PNG được chuyển từ sprite Background của LoadingResources. Checksum áp dụng cho PNG đã chuyển. Ảnh cấu hình `config_back` được đóng gói riêng trong world.zip dưới dạng WebP nếu nhỏ hơn PNG và giữ nguyên từng byte RGBA. Client vẫn đọc được PNG cũ.

## Kiểm thử

Khi đã có bộ HTTP cũ, chạy tại gốc repo trên Linux. Thư mục đích phải mới. Script giữ nguyên các gói khác và chỉ đóng lại mỗi bản `world.zip` khác nhau một lần. Bản chuyển cục bộ không ghi đè cache build của `fixture.py`.

```bash
python3 scripts/startup_image.py out/http out/http-loading
python3 scripts/serve.py out/http-loading
```

Dùng lệnh sau để kiểm tra với thư mục Godot tạm. Nếu đã chạy build mới, thay `out/http-loading` bằng `out/http`.

```bash
(
  set -e
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  XDG_DATA_HOME="$tmp" godot --headless --path client \
    --script "$PWD/scripts/test_startup_image.gd" -- "$PWD/out/http-loading/v2" "$tmp"
)
```

Đã kiểm tra trên Linux Godot 4.7.2 với ảnh 1720 × 842, 1.464.133 byte. Bài thử gọi riêng hai nhánh cache, kiểm tra tên tệp, checksum chữ hoa, chuyển ảnh từ gói cũ, giữ gói nguồn nguyên vẹn và chặn tải tiếp khi ảnh hỏng. `scripts/test_resource_zip.py` kiểm tra thứ tự tải thực qua HTTP với bộ mới. Đã mô phỏng mất mạng và lỗi ghi tệp tạm bằng thư mục dữ liệu riêng. Cả hai giữ nguyên SHA-256 ảnh đã xác minh. Trên tablet Android, lượt cập nhật gói thế giới đã vào được bản đồ. Chưa gây lỗi ghi tệp trên thiết bị thật.
