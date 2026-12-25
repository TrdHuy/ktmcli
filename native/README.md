# Thư viện ktmcore trong game

[Kiểm kê](../docs/migration/core.md) · [Cách tích hợp](../docs/migration/core-runtime.md) · [Epic ktmcore](https://github.com/TrdHuy/ktmcore/issues/1)

Game luôn dùng ktmcore. Thư viện C++20 nằm ở `external/ktmcore`, lớp nối với Godot nằm trong thư mục này và dùng godot-cpp 10.0.1 (API 4.7). `client/src/infra/platform/ktmcore/ktmbridge.gdextension` khai báo thư viện cho từng nền tảng. File nhị phân không commit, nên phải build trước khi mở editor, chạy test hoặc xuất bản.

```sh
git submodule update --init --recursive
export G=/duong/dan/Godot_v4.7.2-stable_linux.x86_64
bash native/build.sh linux
```

Cần Godot 4.7.2, Python 3, CMake 3.22 trở lên, Ninja và trình biên dịch C++20. `native/build.sh` đặt thư viện vào `client/src/infra/platform/ktmcore/` và ghi `client/.godot/extension_list.cfg`. Khi build cho nền tảng khác, build Linux trước để editor nạp được script lúc xuất.

| Nền tảng | Cần có | Lệnh |
|---|---|---|
| Android | ANDROID_NDK_HOME r28, ANDROID_HOME với build-tools 36.1.0 | `bash native/build.sh android` rồi `bash scripts/package.sh` |
| Web | Emscripten 4.0.11, mẫu web_dlink_nothreads | `bash native/build.sh web` rồi `python3 scripts/export_web.py` |
| iOS | macOS Intel, Xcode | `bash native/build.sh ios` rồi `bash scripts/simulator.sh` |

## Kiểm tra

| Lệnh | Nội dung |
|---|---|
| `bash native/check_all_tests.sh 6` | Chạy mọi `scripts/test_*.gd` trên game, báo lỗi khi có SCRIPT ERROR hoặc thiếu PASS |
| `INPUT_ROOT=... bash native/check_reference.sh` | So game với mã C# gốc. Cần các nguồn riêng đã ghim, xem README chính |
| `python3 native/smoke.py host` | Cảnh thử nhỏ, kiểm tra thư viện nạp đúng và các bộ giải mã |
| `python3 native/smoke.py android` | Xuất cảnh thử trên Android, kiểm thư viện trong gói. Ký bằng `native/sign_probe.sh` |
| `python3 native/smoke.py web` | Xuất cảnh thử trên Web. Chạy trong Chrome bằng `native/web_smoke.py` |
| `python3 native/smoke.py ios` | Xuất cảnh thử trên iOS. Chạy trong simulator bằng `native/ios_smoke.sh` |

Cảnh thử in `KTMCORE_PASS api=1 platform=… arch=…`. Gói thử `org.wayfarerlab.coreprobe.m3` tách riêng với gói game.

`--contracts` và `--frozen` của `native/smoke.py host` dùng thêm nguồn riêng đã ghim. Không đưa dữ liệu đó vào log hoặc repo.

### So với GDScript cũ

Game không còn bản GDScript của các luật đã chuyển. `native/baseline.py` lấy chúng từ commit `cab77eea` (tag `baseline/gdscript-20261218`) vào `out/baseline/`, ngoài project. Các bài `scripts/test_core_*.gd` so kết quả của game với bản này. Bản ghim không thay đổi. Khi luật trong ktmcore đổi có chủ ý, sửa bài kiểm tra tương ứng và ghi lý do.
