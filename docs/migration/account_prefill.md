# Điền sẵn tài khoản

Mốc đối chiếu là Client `67914e664ec805c9083f71f6ee1431f7478e4325`.

| Bước | Unity | Godot |
|---|---|---|
| Mở trang đăng nhập | `UILoginGame.cs:148–163` đọc một lần rồi điền hai ô. Người chơi vẫn bấm đăng nhập | Đọc từ `saved_account.gd` mỗi khi mở trang đăng nhập rồi điền hai ô. Người chơi vẫn bấm đăng nhập |
| Đọc lỗi | `LoadSavedAccountInfo.cs:62–88` giữ tệp nếu yêu cầu lỗi. Nếu đã đọc được byte, xóa tệp trước khi giải mã | Mô phỏng bằng bộ nhớ. Không mở hoặc xóa tệp tài khoản |
| Đọc thành công | `LoadSavedAccountInfo.cs:88–113` xử lý BOM, phần chú thích và thuộc tính XML | `account_prefill.gd` nhận bộ đệm đã giải mã, xóa nội dung bộ đệm và đọc mẫu XML tự đóng do hàm ghi tạo ra |
| Đăng nhập thành công | `UILoginGame.prefab:5185,6407` bật sẵn ghi nhớ. `UILoginGame.cs:749–755` chỉ lưu khi tùy chọn này đang bật | Biểu mẫu che mật khẩu, giữ nội dung nếu xác thực thất bại và xóa khi chuyển sang chọn máy chủ. Lưu sau khi máy chủ xác minh thành công nếu đang bật ghi nhớ |

`KTCrypto.cs` để nguyên 136 byte đầu. Với mẫu ngắn, toàn bộ XML nằm trong đoạn này. Do đó không dùng định dạng này để lưu mật khẩu. Godot dùng khóa AES-GCM trong Android Keystore, xem [android_secret.gd](../../client/src/infra/platform/android_secret.gd). Nền tảng không có Keystore thì ẩn lựa chọn ghi nhớ và không lưu gì. Hai bài kiểm thử là [test_remember_account.gd](../../scripts/test_remember_account.gd) và [tablet_keystore.sh](../../scripts/tablet_keystore.sh).

## Chạy lại

Dùng `INPUT_ROOT` trỏ tới nguồn Unity đã ghim và chạy `python3 scripts/test_saved_account.py --godot /đường/dẫn/godot` với .NET 8. Script biên dịch hai lớp tham chiếu vào thư mục tạm. Tất cả thao tác đọc, ghi và xóa tài khoản phía C# sử dụng một đối tượng giả trong bộ nhớ. Dữ liệu thử do chương trình tự tạo và chuyển qua đường ống đến Godot headless.

Đã đạt 11 trường hợp gồm chuỗi ngắn, dài, Unicode, ký tự XML, BOM, thiếu thuộc tính, sai cấu trúc và lỗi đọc. Bài thử dùng khóa giả, tái sử dụng `legacy_bundle.gd` cho phần dữ liệu vượt quá 136 byte. Chưa kiểm tra lưu lâu dài, đăng nhập máy chủ hoặc chuyển dữ liệu thật.
