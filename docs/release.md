# Build và phát hành client Godot

Quy trình theo đúng hợp đồng của repo tổng `TrdHuy/KiemTheMobile`, nên repo tổng gọi được `build.yml` và `release.yml` như với các thành phần khác.

| Nền tảng | File phát hành | Ghi chú |
| --- | --- | --- |
| Android | `Wayfarer-Android.apk` | arm64 và x86_64, ký bằng khóa Synclab qua dịch vụ ký |
| iOS | `Wayfarer-iOS-unsigned.ipa` | Build cho máy thật, iOS 16.3 trở lên, chưa ký. Muốn cài phải ký lại bằng tài khoản Apple Developer |
| Web | `Wayfarer-Web.zip` | Giải nén rồi phục vụ bằng máy chủ web. Xem phần [Giới hạn](#giới-hạn) |

Mỗi bản phát hành có thêm `release-manifest.json`, ghi commit, version, commit của `ktmcore` và `godot-cpp`, địa chỉ máy chủ, dung lượng và SHA-256 của từng file.

## Phát hành bản mới

1. Mở **Actions › Prepare client version › Run workflow** và chọn mức tăng (`patch`, `build`, `minor`, `major`). Workflow mở PR đổi version trong `client/export_presets.cfg`.
2. Merge PR đó. **Release all** tự chạy, build ba nền tảng, kiểm tra rồi tạo tag `product_v<version>` và phát hành.
3. Ở repo tổng, ghim `Client/Godot` vào commit vừa phát hành.

Merge PR khác không tạo bản phát hành. Chỉ cần một nền tảng lỗi là không có tag hay release nào được tạo. Bấm **Re-run failed jobs** để chạy lại.

## Khi repo tổng gọi

| Workflow | Đầu vào | Kết quả |
| --- | --- | --- |
| `build.yml` | `source_sha`, `scope`, `ancestors` | `component-build` có `build-metadata.json`. Với `scope=all` có thêm `component-player-<nền tảng>` |
| `release.yml` | `source_sha` | Release đã publish tại đúng commit đó. Nếu release đã đủ file thì dùng lại, không build lại |

`source_sha` phải là commit có version chưa từng phát hành ở commit khác. Nếu trùng version, workflow dừng và yêu cầu tăng version.

## Cấu hình

- `scripts/release/config.json` giữ địa chỉ máy chủ ghi vào client, tên gói và cấu hình ký. Đổi máy chủ chỉ cần sửa `origin`.
- `signing` trong file đó khai báo dịch vụ ký Synclab, bộ khóa và mã SHA-256 của chứng chỉ. APK build xong được gửi tới dịch vụ để ký, repo này không giữ khóa riêng. APK nhận về sai chứng chỉ hoặc khác nội dung đã gửi thì không phát hành.
- Secret `SYNCLAB_SIGNING_API_KEY_PROD` là API key để gọi dịch vụ ký. Key bị lộ thì thu hồi trên máy chủ ký rồi tạo key khác, không phải đổi khóa ký.
- Secret `KIEMTHE_PROJECT_TOKEN` dùng để mở PR version, vì token mặc định của workflow có thể không được phép mở PR.

Build trên PR dùng khóa tạm và không đọc API key ký. PR version (`release-version/…`) chỉ đổi số nên không chạy build hay test. `release.yml` sẽ build và ký ngay sau khi merge.

## Chạy thử trên máy

Chuẩn bị `G`, `ANDROID_HOME`, `ANDROID_NDK_HOME` và thư viện ktmcore theo [README](../README.md), rồi chạy:

```sh
python3 scripts/release/test_release.py
python3 scripts/release/player.py --platform android --source-sha "$(git rev-parse HEAD)" --output out/release-android
```

Bản Web cần thêm `GODOT_TPZ` và `bash native/build.sh web`. Bản iOS chỉ build được trên macOS với Xcode 26.

## Giới hạn

- iOS tối thiểu 16.3 vì `ktmcore` dùng `std::to_chars` cho số thực, hàm này chỉ có từ phiên bản đó.
- Bản Web chỉ nối WebSocket tới `127.0.0.1` theo [quy định hiện có](migration/browser-link.md). Trang phục vụ phải cung cấp `window.gatewayRoutes`. File ZIP không kèm trang đó, nên mở trực tiếp sẽ chưa đăng nhập được.
- CI kiểm tra bản Web khởi động được trong Chrome và gọi đúng máy chủ. CI không đăng nhập vào game.
